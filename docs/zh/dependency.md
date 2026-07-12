---
translated_from: docs/dependency.md
translated_date: 2026-07-09
---

# 依赖关系图

> 系统依赖、ROS2 依赖、外部仓库、版本锁定

---

## 1. 系统依赖

| 依赖 | 版本 | 使用者 | 安装方式 |
|---|---|---|---|
| Ubuntu | 22.04 (arm64) | 全部 | JetPack 6.0 |
| ROS2 | Humble | 全部 | JetPack SDK |
| CUDA | 12.6 | VSLAM, Nvblox | JetPack SDK |
| cuDNN | 8.9 | 目标检测（预留） | JetPack SDK |
| TensorRT | 8.6 | DNN 推理（预留） | JetPack SDK |
| Docker | 24+ | 容器化 | apt |
| nvidia-docker2 | latest | GPU 直通 | apt |
| Git LFS | latest | 大文件管理 | apt |
| Python | 3.10 | Python Node | apt |

## 2. 核心 ROS2 依赖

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

    subgraph OUR_PKGS["框架 Package"]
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

## 3. NVIDIA Isaac ROS 依赖

| Package | 版本 | GPU | 我们的包装器 |
|---|---|---|---|
| `isaac_ros_visual_slam` | 3.2 | 是 | `visual_slam`（launch + config） |
| `isaac_ros_nvblox` | 3.2 | 是 | `nvblox_mapping`（launch + config） |
| `isaac_ros_nitros` | 3.2 | 是 | （visual_slam 的依赖） |
| `isaac_ros_common` | 3.2 | 否 | （launch 工具、测试辅助） |
| `isaac_ros_visual_slam_interfaces` | 3.2 | 否 | （执行依赖） |

**来源**：预构建于 Isaac ROS Docker 镜像中
**我们不对其进行修改** — 仅通过 launch 文件和参数 YAML 进行包装。

## 4. Nav2 依赖

| Package | 版本 | 用途 |
|---|---|---|
| `nav2_bringup` | 1.1.x (Humble) | 官方 Nav2 bringup launch |
| `nav2_planner` | 1.1.x | Planner 服务器 |
| `nav2_navfn_planner` | 1.1.x | Dijkstra/A* 全局 Planner |
| `nav2_smac_planner` | 1.1.x | Hybrid-A* Planner（可选） |
| `nav2_controller` | 1.1.x | Controller 服务器 |
| `nav2_mppi_controller` | 1.1.x | MPPI 基于采样的 Controller |
| `nav2_behaviors` | 1.1.x | 恢复行为（旋转、后退） |
| `nav2_bt_navigator` | 1.1.x | 行为树导航器 |
| `nav2_costmap_2d` | 1.1.x | 2D Costmap |
| `nav2_voxel_grid` | 1.1.x | 3D 体素 Costmap 层 |
| `nav2_map_server` | 1.1.x | 地图加载/保存 |
| `nav2_amcl` | 1.1.x | 自适应蒙特卡洛定位 |
| `nav2_lifecycle_manager` | 1.1.x | Node 生命周期管理 |
| `nav2_waypoint_follower` | 1.1.x | 航点导航 |
| `nav2_velocity_smoother` | 1.1.x | 速度曲线平滑 |
| `nav2_common` | 1.1.x | 共享工具集 |

## 5. 传感器驱动依赖

| Package | 版本 | 传感器 |
|---|---|---|
| `realsense2_camera` | 4.51+ | Intel RealSense D435/D455 |
| `librealsense2` | 2.54+ | （系统库） |

## 6. Python 依赖

```
# 核心依赖（在 Dockerfile.base 中安装）
numpy scipy matplotlib
pyyaml lark-parser
transformations
opencv-python-headless
jupyter jupyterlab

# 构建工具
colcon-common-extensions colcon-mixin
rosdep rosinstall-generator vcstool

# 开发工具（Dockerfile.dev）
pytest pytest-cov pytest-repeat
pre-commit black isort
ros2-numpy evo
tensorboard
```

## 7. 安装所有依赖

```bash
# 在容器内执行
make deps-install

# 或直接执行
cd /workspaces/ros2_framework
rosdep install --from-paths src --ignore-src -r -y

# 检查缺失的依赖
make deps-check
```

## 8. 版本锁定策略

```yaml
# .gitmodules — 锁定 Isaac ROS submodule
[submodule "third_party/isaac_ros_common"]
    branch = release-3.2

# Dockerfile — 通过摘要标签锁定基础镜像
FROM nvcr.io/nvidia/isaac/ros:aarch64-ros2_humble_<SHA256>

# ROS2 packages — 通过 Humble 发行日期锁定
# 使用 rosdep 配合 Humble 发行版文件
```

## 9. 依赖升级流程

```bash
# 1. 检查依赖更新
rosdep update

# 2. 重新构建基础镜像
make image-base
make image-dev

# 3. 完整清理重新构建
make build-clean

# 4. 运行测试
make test

# 5. 提交更新后的锁定文件
git add .gitmodules docker/Dockerfile.base docker/Dockerfile.dev
git commit -m "deps: 将 Isaac ROS 更新至 3.2.1"
```

## 10. 依赖关系图（完整）

```mermaid
graph TB
    subgraph LEVEL0["第 0 级：系统"]
        CUDA["CUDA 12.6"]
        ROS2["ROS2 Humble"]
        PYTHON["Python 3.10"]
        DOCKER["Docker 24+"]
    end

    subgraph LEVEL1["第 1 级：Isaac ROS Core"]
        IR_CORE["isaac_ros_common"]
        IR_NITROS["isaac_ros_nitros"]
    end

    subgraph LEVEL2["第 2 级：Isaac ROS 模块"]
        IR_VSLAM["isaac_ros_visual_slam"]
        IR_NVBLOX["isaac_ros_nvblox"]
    end

    subgraph LEVEL3["第 3 级：ROS2 生态"]
        NAV2["Nav2（15 个 package）"]
        RS2["realsense2_camera"]
        SLAM_TB["slam_toolbox"]
    end

    subgraph LEVEL4["第 4 级：框架接口"]
        ROBOT_MSGS["robot_msgs"]
    end

    subgraph LEVEL5["第 5 级：框架 Package"]
        PKGS["8 个内部 package"]
    end

    LEVEL0 --> LEVEL1
    LEVEL1 --> LEVEL2
    LEVEL0 --> LEVEL3
    LEVEL2 --> LEVEL5
    LEVEL3 --> LEVEL5
    LEVEL4 --> LEVEL5
    LEVEL5 --> LEVEL5
```
