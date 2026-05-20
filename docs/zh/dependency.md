# 依赖图

> 系统依赖、ROS2 依赖、外部仓库、版本锁定

---

## 1. 系统依赖

| 依赖 | 版本 | 需求方 | 安装方式 |
|---|---|---|---|
| Ubuntu | 22.04 (arm64) | 全部 | JetPack 6.0 |
| ROS2 | Humble | 全部 | JetPack SDK |
| CUDA | 12.6 | VSLAM、Nvblox | JetPack SDK |
| cuDNN | 8.9 | 目标检测（未来） | JetPack SDK |
| TensorRT | 8.6 | DNN 推理（未来） | JetPack SDK |
| Docker | 24+ | 容器化 | apt |
| nvidia-docker2 | 最新 | GPU 透传 | apt |
| Git LFS | 最新 | 大文件 | apt |
| Python | 3.10 | Python 节点 | apt |

## 2. 核心 ROS2 依赖

```mermaid
graph TB
    subgraph ROS2_CORE["ROS2 Humble 核心"]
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

    subgraph OUR_PKGS["框架包"]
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

| 包 | 版本 | GPU | 我们的封装 |
|---|---|---|---|
| `isaac_ros_visual_slam` | 3.2 | 是 | `visual_slam`（launch + config） |
| `isaac_ros_nvblox` | 3.2 | 是 | `nvblox_mapping`（launch + config） |
| `isaac_ros_nitros` | 3.2 | 是 | （visual_slam 的依赖） |
| `isaac_ros_common` | 3.2 | 否 | （launch 工具、测试辅助） |
| `isaac_ros_visual_slam_interfaces` | 3.2 | 否 | （运行依赖） |

**来源**: Isaac ROS Docker 镜像中预编译
**我们绝不修改这些包** — 仅通过 launch 文件和 YAML 参数文件封装调用。

## 4. Nav2 依赖

| 包 | 版本 | 用途 |
|---|---|---|
| `nav2_planner` | 1.1.x | 规划器服务器 |
| `nav2_navfn_planner` | 1.1.x | Dijkstra/A* 全局规划器 |
| `nav2_smac_planner` | 1.1.x | Hybrid-A* 规划器（可选） |
| `nav2_controller` | 1.1.x | 控制器服务器 |
| `nav2_mppi_controller` | 1.1.x | MPPI 采样控制器 |
| `nav2_behaviors` | 1.1.x | 恢复行为（spin、backup） |
| `nav2_bt_navigator` | 1.1.x | 行为树导航器 |
| `nav2_costmap_2d` | 1.1.x | 2D 代价地图 |
| `nav2_voxel_grid` | 1.1.x | 3D 体素层 |
| `nav2_map_server` | 1.1.x | 地图加载/保存 |
| `nav2_amcl` | 1.1.x | 自适应蒙特卡洛定位 |
| `nav2_lifecycle_manager` | 1.1.x | 节点生命周期管理 |
| `nav2_waypoint_follower` | 1.1.x | 航点导航 |
| `nav2_velocity_smoother` | 1.1.x | 速度平滑 |

## 5. Python 依赖

```
# 核心（Dockerfile.base 中安装）
numpy scipy matplotlib
pyyaml lark-parser
transformations
opencv-python-headless
jupyter jupyterlab

# 编译工具
colcon-common-extensions colcon-mixin
rosdep rosinstall-generator vcstool

# 开发工具（Dockerfile.dev 中安装）
pytest pytest-cov pytest-repeat
pre-commit black isort
ros2-numpy evo
tensorboard
```

## 6. 安装所有依赖

```bash
# 容器内
make deps-install

# 或直接使用
cd /workspaces/ros2_framework
rosdep install --from-paths src --ignore-src -r -y

# 检查缺失依赖
make deps-check
```

## 7. 版本锁定策略

```yaml
# .gitmodules — 锁定 Isaac ROS 子模块
[submodule "third_party/isaac_ros_common"]
    branch = release-3.2

# Dockerfile — 通过摘要标签锁定基础镜像
FROM nvcr.io/nvidia/isaac/ros:aarch64-ros2_humble_<SHA256>

# ROS2 包 — 由 Humble 发行版日期锁定
# 使用 rosdep 配合 Humble distro 文件
```

## 8. 依赖升级流程

```bash
# 1. 检查依赖更新
rosdep update

# 2. 重新构建基础镜像
make image-base
make image-dev

# 3. 完整 Clean 编译
make build-clean

# 4. 运行测试
make test

# 5. 提交锁文件
git add .gitmodules docker/Dockerfile.base docker/Dockerfile.dev
git commit -m "deps: 升级 Isaac ROS 至 3.2.1"
```

## 9. 完整依赖层级图

```mermaid
graph TB
    subgraph LEVEL0["第 0 级：系统"]
        CUDA["CUDA 12.6"]
        ROS2["ROS2 Humble"]
        PYTHON["Python 3.10"]
        DOCKER["Docker 24+"]
    end

    subgraph LEVEL1["第 1 级：Isaac ROS 核心"]
        IR_CORE["isaac_ros_common"]
        IR_NITROS["isaac_ros_nitros"]
    end

    subgraph LEVEL2["第 2 级：Isaac ROS 模块"]
        IR_VSLAM["isaac_ros_visual_slam"]
        IR_NVBLOX["isaac_ros_nvblox"]
    end

    subgraph LEVEL3["第 3 级：ROS2 生态"]
        NAV2["Nav2（15 个包）"]
        RS2["realsense2_camera"]
        SLAM_TB["slam_toolbox"]
    end

    subgraph LEVEL4["第 4 级：框架接口"]
        ROBOT_MSGS["robot_msgs"]
    end

    subgraph LEVEL5["第 5 级：框架包"]
        PKGS["8 个内部包"]
    end

    LEVEL0 --> LEVEL1
    LEVEL1 --> LEVEL2
    LEVEL0 --> LEVEL3
    LEVEL2 --> LEVEL5
    LEVEL3 --> LEVEL5
    LEVEL4 --> LEVEL5
    LEVEL5 --> LEVEL5
```
