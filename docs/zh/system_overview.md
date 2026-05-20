# 系统架构总览

> 科研机器人感知导航系统 — 完整架构文档（中文版）

---

## 1. 系统架构

```mermaid
graph TB
    subgraph HARDWARE["🖥️ 硬件层"]
        JETSON["Jetson Orin NX<br/>2048 CUDA 核心<br/>16GB 内存<br/>ARM aarch64"]
        RS["RealSense D455<br/>RGB-D 双目 + IMU"]
        MOTORS["电机驱动<br/>差速底盘"]
    end

    subgraph DOCKER["🐳 Docker 运行环境"]
        subgraph CONTAINERS["服务容器"]
            direction LR
            C1["robot-shell<br/>开发入口"]
            C2["sensors<br/>相机驱动"]
            C3["visual-slam<br/>VIO + 回环检测"]
            C4["nvblox<br/>TSDF/ESDF"]
            C5["nav2<br/>导航栈"]
            C6["rviz<br/>可视化"]
        end

        DDS["DDS 发现<br/>UDP / ROS_DOMAIN_ID"]
        HOSTNET["host 网络模式"]
    end

    subgraph ROS["🤖 ROS2 层"]
        DRIVERS["驱动层<br/>camera_driver"]
        PERCEPTION["感知层<br/>visual_slam / nvblox_mapping"]
        NAVIGATION["导航层<br/>nav2_bringup"]
        CONTROL["控制层<br/>robot_controller"]
        TOOLS["工具层<br/>system_monitor / data_recorder"]
        INTERFACES["接口层<br/>robot_msgs"]
    end

    subgraph APPS["🎯 应用层"]
        SLAM_APP["视觉 SLAM"]
        MAPPING["3D 建图"]
        NAV_APP["自主导航"]
        EXPLORE["自主探索"]
        RESEARCH["强化学习 / 地形分析"]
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

## 2. 模块说明

### 2.1 驱动层 (`src/drivers/`)

| 包名 | 状态 | 说明 |
|---|---|---|
| `camera_driver` | 已激活 | RealSense D435/D455 封装 — RGB、深度、IR 双目、IMU |
| `imu_driver` | 预留 | 外部 IMU（BNO055、ICM-20948） |
| `lidar_driver` | 预留 | 2D/3D LiDAR（RPLIDAR、Ouster） |

**输出接口**:
- 发布 `/camera/color/image_raw`、`/camera/depth/image_rect_raw`、`/camera/depth/color/points`、`/camera/infra1/image_rect_raw`、`/camera/infra2/image_rect_raw`、`/camera/accel/sample`
- 发布 TF：`base_link` → `camera_link` → `camera_*_frame`

### 2.2 感知层 (`src/perception/`)

| 包名 | 状态 | GPU | 说明 |
|---|---|---|---|
| `visual_slam` | 已激活 | 是 | Isaac ROS Visual SLAM — 双目 VIO + 回环检测，发布 `/visual_slam/tracking/odometry` + TF |
| `nvblox_mapping` | 已激活 | 是 | GPU TSDF/ESDF 重建，发布 `/nvblox_node/map_slice` 供 Nav2 使用 |
| `object_detection` | 预留 | 是 | YOLO/DetectNet 目标检测 |
| `sensor_fusion` | 预留 | 部分 | 多传感器卡尔曼滤波融合 |

**数据流**:
```
相机图像 + IMU → visual_slam → TF (map→odom→base_link)
                                odom (nav_msgs/Odometry)
深度图 + 相机内参 + TF → nvblox → TSDF 网格
                                    ESDF 切片 → Nav2 costmap
```

### 2.3 导航层 (`src/navigation/`)

| 包名 | 状态 | 说明 |
|---|---|---|
| `nav2_bringup` | 已激活 | Nav2 导航栈配置 — MPPI 控制器、Smac 规划器（可选）、SLAM Toolbox |
| `path_planning` | 预留 | 自定义全局/局部规划器、强化学习路径规划 |

**规划器**: Navfn（默认）或 Smac Hybrid-A\*（研究模式）
**控制器**: MPPI（模型预测路径积分）— GPU 友好、基于采样
**定位**: SLAM Toolbox（建图模式）或 AMCL（已知地图定位模式）

### 2.4 控制层 (`src/control/`)

| 包名 | 状态 | 说明 |
|---|---|---|
| `robot_controller` | 已激活 | `/cmd_vel` → 电机 PWM/CAN，发布 `/odom`（轮式），看门狗急停 |

### 2.5 工具层 (`src/tools/`)

| 包名 | 状态 | 说明 |
|---|---|---|
| `system_monitor` | 已激活 | 以 1Hz 发布 `robot_msgs/RobotStatus` — GPU 温度、电池电量、错误码 |
| `data_recorder` | 已激活 | 可配置的 ROS2 bag 录制，支持触发条件 |

### 2.6 接口层 (`src/interfaces/`)

| 包名 | 说明 |
|---|---|
| `robot_msgs` | 4 个消息 + 1 个服务 + 1 个动作 — 所有模块单向依赖 |

**自定义消息**:
- `RobotStatus.msg` — 健康状态：运行状态、电池、GPU 温度、错误标志
- `TaskCommand.msg` — 高层任务：导航、探索、巡逻、返航
- `PerceptionOutput.msg` — 感知聚合输出：检测物体、自由空间、地形信息
- `TerrainInfo.msg` — 可通行性地图、地形分类

**服务**: `SetMode.srv` — 切换运行模式
**动作**: `ExploreTask.action` — 自主探索任务，含进度反馈

## 3. 通信架构

```mermaid
graph LR
    subgraph Sensors["传感器"]
        CAM["/camera/*"]
        IMU["/camera/accel/sample"]
    end

    subgraph SLAM["视觉 SLAM"]
        VIO["VIO 管线"]
        LOOP["回环检测"]
    end

    subgraph NVBLOX["Nvblox"]
        TSDF["TSDF 构建"]
        ESDF["ESDF 构建"]
    end

    subgraph NAV2["Nav2 栈"]
        COSTMAP["Costmap 2D"]
        PLANNER["全局规划器"]
        MPPI["MPPI 控制器"]
    end

    subgraph CTRL["控制"]
        MOTOR["电机驱动"]
    end

    CAM -->|"image_rect"| VIO
    IMU -->|"accel"| VIO
    VIO -->|"/tf"| TSDF
    VIO -->|"/tf"| COSTMAP
    CAM -->|"depth + camera_info"| TSDF
    TSDF -->|"ESDF 切片"| ESDF
    ESDF -->|"/nvblox_node/map_slice"| COSTMAP
    COSTMAP -->|"costmap"| PLANNER
    PLANNER -->|"/plan"| MPPI
    MPPI -->|"/cmd_vel"| MOTOR
    VIO -->|"/visual_slam/tracking/odometry"| COSTMAP
```

## 4. 核心设计决策

| 决策 | 理由 |
|---|---|
| Monorepo（非多仓库） | 单一真相源、跨模块原子提交 |
| 自定义 `robot_msgs` 接口包 | 解耦模块 — 模块间无直接依赖 |
| 参数在 `config/` 而非 `share/` | 不受 colcon 编译产物影响、便于版本控制 |
| 三级 launch（系统→模块→组件） | 任一组件可独立启动调试 |
| Docker host 网络 + UDP DDS | 无 NAT 开销、通过 DDS 跨容器自动发现 |
| SHM 传输禁用 | Docker 容器无法轻易共享 `/dev/shm` |
| ccache + CUDA 编译加速 | 增量编译：Orin NX 上从 5 分钟降至 30 秒 |
| Python 负责编排、C++ 负责计算 | Python: launch/监控/录制；C++: 感知管线/控制器 |

## 5. 未来扩展方向

| 模块 | 路径 | 集成方式 |
|---|---|---|
| Isaac Sim | `src/simulation/isaac_sim_bridge/` | 用仿真 Topic 替代真实传感器 |
| 强化学习 | `src/navigation/path_planning/` | Nav2 自定义规划器插件 |
| 机械臂 | `src/control/arm_controller/` | MoveIt2 + 自定义手臂接口 |
| 地形分析 | `src/perception/sensor_fusion/` | 高程图 + 可通行性评估 |
| 多传感器融合 | `src/perception/sensor_fusion/` | LiDAR + 相机 + IMU EKF/UKF |
