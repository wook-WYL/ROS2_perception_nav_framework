# Dependency Map

> 系统依赖、ROS2 依赖、外部仓库、版本锁

---

## 1. System Dependencies

| Dependency | Version | Required By | Install Method |
|---|---|---|---|
| Ubuntu | 22.04 (arm64) | All | JetPack 6.0 |
| ROS2 | Humble | All | JetPack SDK |
| CUDA | 12.6 | VSLAM, Nvblox | JetPack SDK |
| cuDNN | 8.9 | Object detection (future) | JetPack SDK |
| TensorRT | 8.6 | DNN inference (future) | JetPack SDK |
| Docker | 24+ | Containerization | apt |
| nvidia-docker2 | latest | GPU passthrough | apt |
| Git LFS | latest | Large files | apt |
| Python | 3.10 | Python nodes | apt |

## 2. Core ROS2 Dependencies

```mermaid
graph TB
    subgraph ROS2_CORE["ROS2 Humble Core"]
        RCLCPP["rclcpp"]
        RCLPY["rclpy"]
        STD["std_msgs"]
        SENSOR["sensor_msgs"]
        GEOM["geometry_msgs"]
        NAV["nav_msgs"]
        TF2["tf2_ros / tf2_geometry_msgs"]
        CV["cv_bridge"]
        IMG_TRANS["image_transport"]
        CAM_INFO["camera_info_manager"]
        DIAG["diagnostic_msgs"]
        BAG["rosbag2_cpp / rosbag2_transport"]
        LAUNCH["launch / launch_ros"]
    end

    subgraph OUR_PKGS["Framework Packages"]
        direction LR
        MSGS["robot_msgs"]
        CAM["camera_driver"]
        VSLAM["visual_slam"]
        NV["nvblox_mapping"]
        NAV2["nav2_bringup"]
        CTRL["robot_controller"]
        MON["system_monitor"]
        REC["data_recorder"]
    end

    RCLCPP --> MSGS
    RCLCPP --> CAM
    RCLCPP --> VSLAM
    RCLCPP --> CTRL
    RCLCPP --> MON

    STD --> MSGS
    SENSOR --> MSGS
    SENSOR --> CAM
    SENSOR --> VSLAM
    SENSOR --> NV

    GEOM --> MSGS
    GEOM --> VSLAM
    GEOM --> CTRL

    NAV --> MSGS
    NAV --> NV
    NAV --> CTRL

    TF2 --> VSLAM
    TF2 --> NV
    TF2 --> CTRL

    CV --> CAM
    CV --> VSLAM

    IMG_TRANS --> CAM
    CAM_INFO --> CAM
    DIAG --> MON
    BAG --> REC
    LAUNCH --> CAM
    LAUNCH --> VSLAM
    LAUNCH --> NV
    LAUNCH --> NAV2
    LAUNCH --> CTRL
```

## 3. NVIDIA Isaac ROS Dependencies

| Package | Version | GPU | Our Wrapper |
|---|---|---|---|
| `isaac_ros_visual_slam` | 3.2 | Yes | `visual_slam` (launch + config) |
| `isaac_ros_nvblox` | 3.2 | Yes | `nvblox_mapping` (launch + config) |
| `isaac_ros_nitros` | 3.2 | Yes | (dependency of visual_slam) |
| `isaac_ros_common` | 3.2 | No | (launch utils, test helpers) |
| `isaac_ros_visual_slam_interfaces` | 3.2 | No | (exec dependency) |

**Source**: Prebuilt in Isaac ROS Docker image
**We do NOT modify these** — only wrap with launch files and parameter YAMLs.

## 4. Nav2 Dependencies

| Package | Version | Purpose |
|---|---|---|
| `nav2_bringup` | 1.1.x (Humble) | Official Nav2 bringup launch |
| `nav2_planner` | 1.1.x | Planner server |
| `nav2_navfn_planner` | 1.1.x | Dijkstra/A* global planner |
| `nav2_smac_planner` | 1.1.x | Hybrid-A* planner (optional) |
| `nav2_controller` | 1.1.x | Controller server |
| `nav2_mppi_controller` | 1.1.x | MPPI sampling-based controller |
| `nav2_behaviors` | 1.1.x | Recovery behaviors (spin, backup) |
| `nav2_bt_navigator` | 1.1.x | Behavior tree navigator |
| `nav2_costmap_2d` | 1.1.x | 2D costmap |
| `nav2_voxel_grid` | 1.1.x | 3D voxel costmap layer |
| `nav2_map_server` | 1.1.x | Map loading/saving |
| `nav2_amcl` | 1.1.x | Adaptive Monte Carlo localization |
| `nav2_lifecycle_manager` | 1.1.x | Node lifecycle management |
| `nav2_waypoint_follower` | 1.1.x | Waypoint navigation |
| `nav2_velocity_smoother` | 1.1.x | Velocity profile smoothing |
| `nav2_common` | 1.1.x | Shared utilities |

## 5. Sensor Driver Dependencies

| Package | Version | Sensor |
|---|---|---|
| `realsense2_camera` | 4.51+ | Intel RealSense D435/D455 |
| `librealsense2` | 2.54+ | (system library) |

## 6. Python Dependencies

```
# Core (installed in Dockerfile.base)
numpy scipy matplotlib
pyyaml lark-parser
transformations
opencv-python-headless
jupyter jupyterlab

# Build tools
colcon-common-extensions colcon-mixin
rosdep rosinstall-generator vcstool

# Dev tools (Dockerfile.dev)
pytest pytest-cov pytest-repeat
pre-commit black isort
ros2-numpy evo
tensorboard
```

## 7. Install All Dependencies

```bash
# Inside container
make deps-install

# Or directly
cd /workspaces/ros2_framework
rosdep install --from-paths src --ignore-src -r -y

# Check what's missing
make deps-check
```

## 8. Version Lock Strategy

```yaml
# .gitmodules — pin Isaac ROS submodule
[submodule "third_party/isaac_ros_common"]
    branch = release-3.2

# Dockerfile — pin base image by digest tag
FROM nvcr.io/nvidia/isaac/ros:aarch64-ros2_humble_<SHA256>

# ROS2 packages — pinned by Humble release date
# Use rosdep with Humble distro file
```

## 9. Dependency Upgrade Procedure

```bash
# 1. Check for dependency updates
rosdep update

# 2. Rebuild base image
make image-base
make image-dev

# 3. Full clean rebuild
make build-clean

# 4. Run tests
make test

# 5. Commit updated lock files
git add .gitmodules docker/Dockerfile.base docker/Dockerfile.dev
git commit -m "deps: update Isaac ROS to 3.2.1"
```

## 10. Dependency Graph (Full)

```mermaid
graph TB
    subgraph LEVEL0["Level 0: System"]
        CUDA["CUDA 12.6"]
        ROS2["ROS2 Humble"]
        PYTHON["Python 3.10"]
        DOCKER["Docker 24+"]
    end

    subgraph LEVEL1["Level 1: Isaac ROS Core"]
        IR_CORE["isaac_ros_common"]
        IR_NITROS["isaac_ros_nitros"]
    end

    subgraph LEVEL2["Level 2: Isaac ROS Modules"]
        IR_VSLAM["isaac_ros_visual_slam"]
        IR_NVBLOX["isaac_ros_nvblox"]
    end

    subgraph LEVEL3["Level 3: ROS2 Ecosystem"]
        NAV2["Nav2 (15 packages)"]
        RS2["realsense2_camera"]
        SLAM_TB["slam_toolbox"]
    end

    subgraph LEVEL4["Level 4: Framework Interfaces"]
        ROBOT_MSGS["robot_msgs"]
    end

    subgraph LEVEL5["Level 5: Framework Packages"]
        PKGS["8 internal packages"]
    end

    LEVEL0 --> LEVEL1
    LEVEL1 --> LEVEL2
    LEVEL0 --> LEVEL3
    LEVEL2 --> LEVEL5
    LEVEL3 --> LEVEL5
    LEVEL4 --> LEVEL5
    LEVEL5 --> LEVEL5
```
