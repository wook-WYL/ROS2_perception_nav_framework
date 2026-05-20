# 包树与依赖图

> 所有包列表、依赖关系、耦合度分析

---

## 1. 包依赖图

```mermaid
graph TB
    subgraph EXTERNAL["外部依赖（Isaac ROS / ROS2）"]
        IR_VSLAM["isaac_ros_visual_slam"]
        IR_NVBLOX["isaac_ros_nvblox"]
        IR_NITROS["isaac_ros_nitros"]
        N2_BRINGUP["nav2_bringup"]
        N2_MPPI["nav2_mppi_controller"]
        N2_SMAC["nav2_smac_planner"]
        RS2["realsense2_camera"]
    end

    subgraph INTERFACES["接口层（无内部依赖）"]
        ROBOT_MSGS["robot_msgs<br/>4 msg + 1 srv + 1 action"]
    end

    subgraph DRIVERS["驱动层"]
        CAM_DRV["camera_driver<br/>→ robot_msgs<br/>→ realsense2_camera"]
    end

    subgraph PERCEPTION["感知层"]
        VSLAM["visual_slam<br/>→ robot_msgs<br/>→ isaac_ros_visual_slam"]
        NVBLOX["nvblox_mapping<br/>→ robot_msgs<br/>→ isaac_ros_nvblox"]
    end

    subgraph NAVIGATION["导航层"]
        NAV2["nav2_bringup<br/>→ robot_msgs<br/>→ nav2_*（7 个包）"]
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
    RS2 --> CAM_DRV
```

## 2. 完整包列表

### 2.1 内部包（8 个已激活 + 6 个预留）

| 包名 | 路径 | 类型 | 状态 | 语言 |
|---|---|---|---|---|
| `robot_msgs` | `src/interfaces/robot_msgs` | 接口 | **已激活** | ROS2 .msg/.srv/.action |
| `visual_slam` | `src/perception/visual_slam` | 感知 | **已激活** | Python+Launch |
| `nvblox_mapping` | `src/perception/nvblox` | 感知 | **已激活** | Python+Launch |
| `nav2_bringup` | `src/navigation/nav2_bringup` | 导航 | **已激活** | Python+Launch+Config |
| `robot_controller` | `src/control/robot_controller` | 控制 | **已激活** | Python |
| `camera_driver` | `src/drivers/camera_driver` | 驱动 | **已激活** | Python+Launch |
| `system_monitor` | `src/tools/system_monitor` | 工具 | **已激活** | Python |
| `data_recorder` | `src/tools/data_recorder` | 工具 | **已激活** | Python |

| 包名 | 路径 | 状态 |
|---|---|---|
| `sensor_msgs` | `src/interfaces/sensor_msgs` | 预留 — 自定义传感器接口 |
| `object_detection` | `src/perception/object_detection` | 预留 — YOLO/DetectNet |
| `sensor_fusion` | `src/perception/sensor_fusion` | 预留 — EKF/多传感器 |
| `path_planning` | `src/navigation/path_planning` | 预留 — RL 规划器 |
| `imu_driver` | `src/drivers/imu_driver` | 预留 — 外部 IMU |
| `lidar_driver` | `src/drivers/lidar_driver` | 预留 — LiDAR |
| `isaac_sim_bridge` | `src/simulation/isaac_sim_bridge` | 预留 — Isaac Sim |

### 2.2 外部依赖

| 包名 | 来源 | 类型 | GPU |
|---|---|---|---|
| `isaac_ros_visual_slam` | NVIDIA Isaac ROS 3.2 | 感知 | 是 |
| `isaac_ros_nvblox` | NVIDIA Isaac ROS 3.2 | 3D 建图 | 是 |
| `isaac_ros_nitros` | NVIDIA Isaac ROS 3.2 | 计算图 | 是 |
| `isaac_ros_common` | NVIDIA Isaac ROS 3.2 | 工具 | 否 |
| `nav2_bringup` | ROS2 Nav2 | 导航 | 否 |
| `nav2_mppi_controller` | ROS2 Nav2 | 控制器 | 否 |
| `nav2_smac_planner` | ROS2 Nav2 | 规划器 | 否 |
| `nav2_navfn_planner` | ROS2 Nav2 | 规划器 | 否 |
| `nav2_amcl` | ROS2 Nav2 | 定位 | 否 |
| `slam_toolbox` | ROS2 Slam Toolbox | SLAM | 否 |
| `realsense2_camera` | Intel RealSense | 驱动 | 否 |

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
    end

    subgraph L2["第 2 级：依赖 robot_msgs + 外部包"]
        VSLAM["visual_slam ↓ isaac_ros_visual_slam"]
        NV["nvblox_mapping ↓ isaac_ros_nvblox"]
        NAV["nav2_bringup ↓ nav2_*（7 个包）"]
    end

    L0 --> L1
    L0 --> L2
    EXTERN["外部（Isaac ROS）"] -.-> L2
```

**耦合规则**：
- 包之间 **无直接依赖**（除 `robot_msgs` 接口层）
- 所有模块仅通过 **topic/service/action** 通信
- `robot_msgs` 是唯一的共享依赖 — 修改它 = 全部模块需重新编译

## 4. 各包依赖明细

### robot_msgs
```
编译依赖: ament_cmake、rosidl_default_generators
数据依赖: geometry_msgs、std_msgs、sensor_msgs、nav_msgs
运行依赖: rosidl_default_runtime
被依赖者: 所有内部包（L1+L2）
```

### camera_driver
```
编译依赖: ament_cmake、ament_cmake_python、rclcpp、rclpy、
         sensor_msgs、cv_bridge、image_transport
数据依赖: robot_msgs
运行依赖: realsense2_camera、ros2launch
```

### visual_slam
```
编译依赖: ament_cmake、ament_cmake_python、rclcpp、rclpy、
         std_msgs、sensor_msgs、geometry_msgs、tf2_ros、cv_bridge
数据依赖: robot_msgs、isaac_ros_visual_slam、isaac_ros_nitros
运行依赖: isaac_ros_visual_slam_interfaces、ros2launch
```

### nvblox_mapping
```
编译依赖: ament_cmake、ament_cmake_python、rclcpp、rclpy、
         std_msgs、sensor_msgs、geometry_msgs、nav_msgs、
         tf2_ros、tf2_geometry_msgs
数据依赖: robot_msgs
运行依赖: isaac_ros_nvblox、ros2launch
```

### nav2_bringup
```
编译依赖: ament_cmake、ament_cmake_python、nav2_common
数据依赖: robot_msgs、nav2_bringup、nav2_planner、nav2_controller、
         nav2_behaviors、nav2_bt_navigator、nav2_waypoint_follower、
         nav2_velocity_smoother、nav2_costmap_2d、nav2_voxel_grid、
         nav2_map_server、nav2_amcl、nav2_lifecycle_manager、
         nav2_mppi_controller
运行依赖: ros2launch
```

## 5. 编译顺序

```mermaid
graph TB
    STEP1["1. robot_msgs<br/>（无内部依赖）"]
    STEP2["2. 所有 L1 包<br/>（camera_driver、robot_controller、<br/>system_monitor、data_recorder）"]
    STEP3["3. L2 包<br/>（visual_slam、nvblox_mapping、<br/>nav2_bringup）"]

    STEP1 --> STEP2
    STEP2 --> STEP3
```

`colcon build` 自动解析依赖顺序，无需手动指定。

## 6. 新增包检查清单

新增包时必须提供：

- [ ] `package.xml` — 声明 `buildtool_depend`、`depend`、`exec_depend`
- [ ] `CMakeLists.txt` / `setup.py` — 编译入口
- [ ] `resource/<package_name>` — ament 索引标记
- [ ] `config/<name>_params.yaml` — 参数文件（如有）
- [ ] `launch/<name>_bringup.launch.py` — 独立启动文件（如有）
- [ ] 节点脚本（`<package>/<node>.py` 或 C++ 源文件）
- [ ] 模块级 launch 入口注册到 `launch/<module>/`
- [ ] （可选）注册到 `launch/system/system_bringup.launch.py`
