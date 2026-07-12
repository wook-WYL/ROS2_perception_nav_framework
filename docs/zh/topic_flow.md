---
status: current
last_verified: 2026-07-09
verified_against: config/camera/gemini335l_params.yaml + launch/navigation/navigation_pipeline.launch.py + src/navigation/costmap_bridge/costmap_bridge/map_bridge.py
translated_from: docs/topic_flow.md
translated_date: 2026-07-09
---

# Topic 数据流与数据管道

> Topic 发布链、消息类型、QoS 配置

---

## 1. Topic 数据流

```mermaid
graph LR
    subgraph HOST["HOST: 相机"]
        CAM_IR1["/camera/left_ir/image_raw<br/>sensor_msgs/Image"]
        CAM_IR2["/camera/right_ir/image_raw<br/>sensor_msgs/Image"]
        CAM_DEPTH["/camera/depth/image_raw<br/>sensor_msgs/Image"]
        CAM_CINFO["/camera/depth/camera_info<br/>sensor_msgs/CameraInfo"]
        CAM_POINTS["/camera/depth/points<br/>sensor_msgs/PointCloud2"]
        CAM_IMU["/camera/accel/sample<br/>sensor_msgs/Imu"]
    end

    subgraph DOCKER["Docker: 感知"]
        VSLAM_NODE["visual_slam_node<br/>(Isaac ROS GPU)"]
        NVBLOX_NODE["nvblox_node<br/>(Isaac ROS GPU)"]
    end

    subgraph SLAM_OUT["SLAM 输出"]
        VSLAM_ODOM["/visual_slam/tracking/odometry<br/>nav_msgs/Odometry"]
    end

    subgraph NVBLOX_OUT["Nvblox 输出"]
        NV_MAP["/nvblox_node/map_slice<br/>nav_msgs/OccupancyGrid"]
        NV_MESH["/nvblox_node/mesh<br/>visualization_msgs/Marker"]
    end

    subgraph BRIDGE["Costmap Bridge"]
        MAP_BRIDGE["map_bridge<br/>QoS 中继"]
    end

    subgraph NAV2["Nav2 处理"]
        COSTMAP["costmap_2d"]
        PLANNER["planner_server"]
        CONTROLLER["controller_server<br/>(MPPI)"]
    end

    subgraph NAV_OUT["Nav2 输出"]
        PLAN["/plan<br/>nav_msgs/Path"]
        LOCAL_PLAN["/local_plan<br/>nav_msgs/Path"]
        CMD_VEL["/cmd_vel<br/>geometry_msgs/Twist"]
    end

    CAM_IR1 --> VSLAM_NODE
    CAM_IR2 --> VSLAM_NODE
    CAM_IMU --> VSLAM_NODE
    VSLAM_NODE --> VSLAM_ODOM

    CAM_DEPTH --> NVBLOX_NODE
    CAM_CINFO --> NVBLOX_NODE
    NVBLOX_NODE --> NV_MAP
    NVBLOX_NODE --> NV_MESH

    NV_MAP --> MAP_BRIDGE
    MAP_BRIDGE -->|"/map (TRANSIENT_LOCAL)"| COSTMAP
    CAM_POINTS --> COSTMAP
    VSLAM_ODOM --> COSTMAP

    COSTMAP --> PLANNER
    PLANNER --> PLAN
    PLAN --> CONTROLLER
    COSTMAP --> CONTROLLER
    CONTROLLER --> LOCAL_PLAN
    CONTROLLER --> CMD_VEL
```

## 2. 完整 Topic 目录

### 2.1 相机 Topic（HOST — 由 `orbbec_camera_node` 发布）

| Topic | 类型 | QoS | 频率 | 消费者 |
|-------|------|-----|------|----------|
| `/camera/left_ir/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Visual SLAM（左目立体） |
| `/camera/left_ir/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Visual SLAM |
| `/camera/right_ir/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Visual SLAM（右目立体） |
| `/camera/right_ir/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Visual SLAM |
| `/camera/depth/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Nvblox |
| `/camera/depth/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Nvblox |
| `/camera/depth/points` | `sensor_msgs/PointCloud2` | SENSOR_DATA | 30 Hz | Nav2 local costmap |
| `/camera/color/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | RViz, 录制 |
| `/camera/accel/sample` | `sensor_msgs/Imu` | SENSOR_DATA | 200 Hz | Visual SLAM（可选） |

### 2.2 Visual SLAM Topic（Docker — 由 `visual_slam_node` 发布）

| Topic | 类型 | 频率 | 消费者 |
|-------|------|------|----------|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | ~30 Hz | Nav2, Nvblox |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | ~30 Hz | RViz, 录制 |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | 所有模块 |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | 所有模块 |

### 2.3 Nvblox Topic（Docker — 由 `nvblox_node` 发布）

| Topic | 类型 | 频率 | 消费者 |
|-------|------|------|----------|
| `/nvblox_node/map_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | costmap_bridge → Nav2 global costmap |
| `/nvblox_node/combined_esdf_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2, RViz |
| `/nvblox_node/mesh` | `visualization_msgs/Marker` | ~5 Hz | RViz（3D 可视化） |

### 2.4 Costmap Bridge Topic（Docker — 由 `map_bridge` 发布）

| Topic | 类型 | 频率 | 消费者 |
|-------|------|------|----------|
| `/map` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2 global costmap（TRANSIENT_LOCAL QoS） |

### 2.5 Nav2 Topic（Docker）

| Topic | 类型 | 频率 | 发布者 | 消费者 |
|-------|------|------|-----------|----------|
| `/plan` | `nav_msgs/Path` | 按需计算 | planner_server | controller_server, RViz |
| `/local_plan` | `nav_msgs/Path` | 20 Hz | controller_server (MPPI) | RViz |
| `/cmd_vel` | `geometry_msgs/Twist` | 20 Hz | velocity_smoother | robot_controller |
| `/global_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 0.5 Hz | global_costmap | RViz |
| `/local_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 2 Hz | local_costmap | RViz |

### 2.6 机器人状态

| Topic | 类型 | 频率 | 发布者 | 消费者 |
|-------|------|------|-----------|----------|
| `/robot_status` | `robot_msgs/RobotStatus` | 1 Hz | system_monitor | Behavior tree, RViz overlay |

## 3. QoS 配置策略

| 配置 | 持久性 | 可靠性 | 适用场景 |
|---------|-----------|-------------|----------|
| `SENSOR_DATA` | VOLATILE | BEST_EFFORT | 相机图像、点云（高吞吐、可容忍丢失） |
| `SYSTEM_DEFAULT` | VOLATILE | RELIABLE | 大多数 Topic — 里程计、路径、cmd_vel |
| `TRANSIENT_LOCAL` | TRANSIENT_LOCAL | RELIABLE | `/map`（来自 costmap_bridge — 后加入者需要历史数据） |

## 4. 关键 Topic 依赖链

```
/camera/left_ir/image_raw  ─┐
/camera/right_ir/image_raw  ─┤──→ visual_slam_node ──→ /tf + /odom
/camera/accel/sample        ─┘                              │
                                                     ┌──────┘
                                                     ▼
/camera/depth/image_raw ──→ nvblox_node ──→ /nvblox_node/map_slice
                                                     │
                                                     ▼
                                              map_bridge ──→ /map
                                                     │
                                                     ▼
                                              Nav2 Global Costmap
                                                     │
                                              planner_server ──→ /plan
                                                     │
                                              controller_server ──→ /cmd_vel
```

## 5. 数据录制过滤器

```bash
# 录制感知管道
ros2 bag record \
  /camera/left_ir/image_raw \
  /camera/right_ir/image_raw \
  /camera/depth/image_raw \
  /visual_slam/tracking/odometry \
  /nvblox_node/map_slice \
  /tf /tf_static \
  -o data/bags/perception_test

# 录制导航管道
ros2 bag record \
  /map /plan /local_plan /cmd_vel \
  /global_costmap/costmap_raw \
  /local_costmap/costmap_raw \
  -o data/bags/navigation_test

# 录制所有内容（排除高负载点云）
ros2 bag record -a \
  --exclude '/camera/depth/points' \
  -o data/bags/session
```

## 6. Topic 调试命令

```bash
# 列出所有活跃 Topic
ros2 topic list

# 检查发布频率
ros2 topic hz /camera/depth/points

# 检查带宽
ros2 topic bw /camera/depth/points

# 查看单条消息
ros2 topic echo /robot_status --once

# 查看消息定义
ros2 interface show robot_msgs/msg/RobotStatus

# 查看 Topic 信息（发布者、订阅者、QoS）
ros2 topic info /map --verbose

# 查找某个 Topic 上的通信节点
ros2 topic info /tf
```
