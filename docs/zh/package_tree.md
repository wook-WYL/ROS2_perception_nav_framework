---
status: current
last_verified: 2026-07-09
verified_against: src/ package.xml files
translated_from: docs/package_tree.md
translated_date: 2026-07-09
---

# Package 树与依赖关系图

> 所有 Package 列表、依赖关系、耦合度分析

---

## 1. Package 依赖关系图

```mermaid
graph TB
    subgraph EXTERNAL["外部依赖 (Isaac ROS / ROS2)"]
        IR_VSLAM["isaac_ros_visual_slam"]
        IR_NVBLOX["isaac_ros_nvblox"]
        IR_NITROS["isaac_ros_nitros"]
        N2_BRINGUP["nav2_bringup"]
        N2_MPPI["nav2_mppi_controller"]
        N2_SMAC["nav2_smac_planner"]
        OBB["orbbec_camera"]
    end

    subgraph INTERFACES["接口层 (0 个内部依赖)"]
        ROBOT_MSGS["robot_msgs<br/>4 msg + 1 srv + 1 action"]
    end

    subgraph DRIVERS["驱动层"]
        CAM_DRV["camera_driver<br/>→ robot_msgs<br/>→ orbbec_camera"]
    end

    subgraph PERCEPTION["感知层"]
        VSLAM["visual_slam<br/>→ robot_msgs<br/>→ isaac_ros_visual_slam"]
        NVBLOX["nvblox_mapping<br/>→ robot_msgs<br/>→ isaac_ros_nvblox"]
    end

    subgraph NAVIGATION["导航层"]
        NAV2["nav2_bringup<br/>→ robot_msgs<br/>→ nav2_* (7 个包)"]
        BRIDGE["costmap_bridge<br/>→ rclpy"]
    end

    subgraph CONTROL["控制层"]
        CTRL["robot_controller<br/>→ robot_msgs"]
    end

    subgraph TOOLS["工具层"]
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

## 2. 完整 Package 列表

### 2.1 内部 Package（8 个活跃 + 7 个预留）

| Package | 路径 | 类型 | 状态 | 语言 |
|---------|------|------|--------|----------|
| `robot_msgs` | `src/interfaces/robot_msgs` | 接口 | **活跃** | ROS2 .msg/.srv/.action |
| `visual_slam` | `src/perception/visual_slam` | 感知 | **活跃** | Python+Launch |
| `nvblox_mapping` | `src/perception/nvblox` | 感知 | **活跃** | Python+Launch |
| `nav2_bringup` | `src/navigation/nav2_bringup` | 导航 | **活跃** | Python+Launch+Config |
| `costmap_bridge` | `src/navigation/costmap_bridge` | 导航 | **活跃** | Python |
| `robot_controller` | `src/control/robot_controller` | 控制 | **活跃**（桩） | Python |
| `camera_driver` | `src/drivers/camera_driver` | 驱动 | **活跃** | Python+Launch |
| `system_monitor` | `src/tools/system_monitor` | 工具 | **活跃**（桩） | Python |
| `data_recorder` | `src/tools/data_recorder` | 工具 | **活跃**（桩） | Python |

| Package | 路径 | 状态 |
|---------|------|--------|
| `sensor_msgs` | `src/interfaces/sensor_msgs` | 预留 — 自定义传感器接口 |
| `object_detection` | `src/perception/object_detection` | 预留 — YOLO/DetectNet |
| `sensor_fusion` | `src/perception/sensor_fusion` | 预留 — EKF/多传感器 |
| `path_planning` | `src/navigation/path_planning` | 预留 — RL Planner |
| `imu_driver` | `src/drivers/imu_driver` | 预留 — 外部 IMU |
| `lidar_driver` | `src/drivers/lidar_driver` | 预留 — LiDAR |
| `isaac_sim_bridge` | `src/simulation/isaac_sim_bridge` | 预留 — Isaac Sim |

> **注意**: `nvblox_mapping` 是 package 名，但其目录为 `src/perception/nvblox/`。在 `ros2 launch` 命令中始终使用 package 名。

### 2.2 外部依赖

| Package | 提供方 | 类型 | GPU |
|---------|----------|------|-----|
| `isaac_ros_visual_slam` | NVIDIA Isaac ROS 3.2 | 感知 | 是 |
| `isaac_ros_nvblox` | NVIDIA Isaac ROS 3.2 | 3D 建图 | 是 |
| `isaac_ros_nitros` | NVIDIA Isaac ROS 3.2 | 计算图 | 是 |
| `isaac_ros_common` | NVIDIA Isaac ROS 3.2 | 工具集 | 否 |
| `nav2_bringup` | ROS2 Nav2 | 导航 | 否 |
| `nav2_mppi_controller` | ROS2 Nav2 | Controller | 否 |
| `nav2_smac_planner` | ROS2 Nav2 | Planner | 否 |
| `nav2_navfn_planner` | ROS2 Nav2 | Planner | 否 |
| `nav2_amcl` | ROS2 Nav2 | 定位 | 否 |
| `slam_toolbox` | ROS2 Slam Toolbox | SLAM | 否 |
| `orbbec_camera` | Orbbec SDK ROS2 | 驱动 | 否 |
| `rclcpp` / `rclpy` | ROS2 Core | 运行时 | 否 |
| `tf2_ros` | ROS2 Geometry | TF | 否 |
| `cv_bridge` | ROS2 Vision | 图像桥接 | 否 |
| `image_transport` | ROS2 Image | 传输 | 否 |

## 3. 耦合度分析

```mermaid
graph LR
    subgraph L0["第 0 级：零内部依赖"]
        MSGS["robot_msgs"]
    end

    subgraph L1["第 1 级：仅依赖 robot_msgs"]
        CAM["camera_driver"]
        CTRL["robot_controller"]
        MON["system_monitor"]
        REC["data_recorder"]
        BR["costmap_bridge"]
    end

    subgraph L2["第 2 级：依赖 robot_msgs + 外部"]
        VSLAM["visual_slam ↓ isaac_ros_visual_slam"]
        NV["nvblox_mapping ↓ isaac_ros_nvblox"]
        NAV["nav2_bringup ↓ nav2_* (7 个包)"]
    end

    L0 --> L1
    L0 --> L2
    EXTERN["外部依赖 (Isaac ROS)"] -.-> L2
```

**耦合规则**：
- Package 之间 **无直接依赖**（除 `robot_msgs` 接口层）
- 所有模块仅通过 **Topic/Service/Action** 通信
- `robot_msgs` 是唯一的共享依赖 — 修改它 = 全部模块需重新编译

## 4. 编译顺序

```mermaid
graph TB
    STEP1["1. robot_msgs<br/>（无内部依赖）"]
    STEP2["2. 所有 L1 级 package<br/>（camera_driver, costmap_bridge, robot_controller,<br/>system_monitor, data_recorder）"]
    STEP3["3. L2 级 package<br/>（visual_slam, nvblox_mapping,<br/>nav2_bringup）"]

    STEP1 --> STEP2
    STEP2 --> STEP3
```

`colcon build` 自动解析依赖顺序，无需手动指定。上述仅为逻辑顺序说明。

## 5. 新增 Package 检查清单

新增 package 时必须提供：

- [ ] `package.xml` — 声明 `buildtool_depend`、`depend`、`exec_depend`
- [ ] `CMakeLists.txt` / `setup.py` — 编译入口
- [ ] `resource/<package_name>` — ament index 标记
- [ ] `config/<name>_params.yaml` — 参数文件（如有）
- [ ] `launch/<name>_bringup.launch.py` — 独立启动文件（如有）
- [ ] Node 脚本（`<package>/<node>.py` 或 C++ 源）
- [ ] 模块级 launch 入口注册到 `launch/<module>/`
- [ ] （可选）注册到 `launch/system/system_bringup.launch.py`
