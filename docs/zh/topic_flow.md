# Topic 数据流

> Topic 发布链、消息类型、QoS 配置

---

## 1. 完整 Topic 数据流

```mermaid
graph LR
    subgraph INPUT["传感器输入"]
        CAM_COLOR["/camera/color/image_raw<br/>sensor_msgs/Image"]
        CAM_DEPTH["/camera/depth/image_rect_raw<br/>sensor_msgs/Image"]
        CAM_CINFO["/camera/depth/camera_info<br/>sensor_msgs/CameraInfo"]
        CAM_INFRA1["/camera/infra1/image_rect_raw<br/>sensor_msgs/Image"]
        CAM_INFRA2["/camera/infra2/image_rect_raw<br/>sensor_msgs/Image"]
        CAM_POINTS["/camera/depth/color/points<br/>sensor_msgs/PointCloud2"]
        CAM_IMU["/camera/accel/sample<br/>sensor_msgs/Imu"]
    end

    subgraph PERCEPTION["感知处理"]
        VSLAM_NODE["visual_slam_node<br/>（Isaac ROS GPU）"]
        NVBLOX_NODE["nvblox_node<br/>（Isaac ROS GPU）"]
    end

    subgraph SLAM_OUT["SLAM 输出"]
        VSLAM_ODOM["/visual_slam/tracking/odometry<br/>nav_msgs/Odometry"]
        VSLAM_PATH["/visual_slam/tracking/vo_pose<br/>geometry_msgs/PoseStamped"]
    end

    subgraph NVBLOX_OUT["Nvblox 输出"]
        NV_MESH["/nvblox_node/mesh<br/>visualization_msgs/Marker"]
        NV_MAP["/nvblox_node/map_slice<br/>nav_msgs/OccupancyGrid"]
        NV_ESDF["/nvblox_node/combined_esdf_slice<br/>nav_msgs/OccupancyGrid"]
    end

    subgraph NAV2["Nav2 处理"]
        COSTMAP["costmap_2d"]
        PLANNER["planner_server"]
        CONTROLLER["controller_server<br/>（MPPI）"]
    end

    subgraph NAV_OUT["Nav2 输出"]
        PLAN["/plan<br/>nav_msgs/Path"]
        LOCAL_PLAN["/local_plan<br/>nav_msgs/Path"]
        CMD_VEL["/cmd_vel<br/>geometry_msgs/Twist"]
    end

    subgraph CTRL["控制"]
        MOTOR["robot_controller"]
    end

    subgraph STATUS["状态"]
        ROBOT_STAT["/robot_status<br/>robot_msgs/RobotStatus"]
    end

    CAM_INFRA1 --> VSLAM_NODE
    CAM_INFRA2 --> VSLAM_NODE
    CAM_IMU --> VSLAM_NODE
    VSLAM_NODE --> VSLAM_ODOM
    VSLAM_NODE --> VSLAM_PATH

    CAM_DEPTH --> NVBLOX_NODE
    CAM_CINFO --> NVBLOX_NODE
    NVBLOX_NODE --> NV_MESH
    NVBLOX_NODE --> NV_MAP
    NVBLOX_NODE --> NV_ESDF

    CAM_POINTS --> COSTMAP
    NV_MAP --> COSTMAP
    VSLAM_ODOM --> COSTMAP
    COSTMAP --> PLANNER
    PLANNER --> PLAN
    PLAN --> CONTROLLER
    COSTMAP --> CONTROLLER
    CONTROLLER --> LOCAL_PLAN
    CONTROLLER --> CMD_VEL

    CMD_VEL --> MOTOR
    MONITOR["system_monitor"] --> ROBOT_STAT
```

## 2. 完整 Topic 目录

### 2.1 相机 Topics（由 `camera_driver` / `realsense2_camera` 发布）

| Topic | 类型 | QoS | 频率 | 消费者 |
|---|---|---|---|---|
| `/camera/color/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | RViz、录制 |
| `/camera/depth/image_rect_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Nvblox |
| `/camera/depth/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Nvblox |
| `/camera/depth/color/points` | `sensor_msgs/PointCloud2` | SENSOR_DATA | 30 Hz | Nav2 costmap |
| `/camera/infra1/image_rect_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | 视觉 SLAM（左） |
| `/camera/infra2/image_rect_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | 视觉 SLAM（右） |
| `/camera/accel/sample` | `sensor_msgs/Imu` | SENSOR_DATA | 200 Hz | 视觉 SLAM |

### 2.2 视觉 SLAM Topics（由 `visual_slam_node` 发布）

| Topic | 类型 | 频率 | 消费者 |
|---|---|---|---|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | ~30 Hz | Nav2、Nvblox、TF |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | ~30 Hz | RViz、录制 |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | 所有模块 |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | 所有模块 |

### 2.3 Nvblox Topics（由 `nvblox_node` 发布）

| Topic | 类型 | 频率 | 消费者 |
|---|---|---|---|
| `/nvblox_node/mesh` | `visualization_msgs/Marker` | ~5 Hz | RViz（3D 可视化） |
| `/nvblox_node/map_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2 全局 costmap |
| `/nvblox_node/combined_esdf_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2、RViz |

### 2.4 Nav2 Topics

| Topic | 类型 | 频率 | 发布者 | 消费者 |
|---|---|---|---|---|
| `/map` | `nav_msgs/OccupancyGrid` | latch | SLAM Toolbox / map_server | Nav2 costmap、RViz |
| `/odom` | `nav_msgs/Odometry` | ~30 Hz | VSLAM / 轮式里程计 | Nav2、TF |
| `/plan` | `nav_msgs/Path` | 按需计算 | planner_server | controller_server、RViz |
| `/local_plan` | `nav_msgs/Path` | 20 Hz | controller_server（MPPI） | RViz |
| `/cmd_vel` | `geometry_msgs/Twist` | 20 Hz | controller_server | robot_controller |
| `/local_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 2 Hz | costmap_2d | RViz |
| `/global_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 0.5 Hz | costmap_2d | RViz |

### 2.5 机器人状态

| Topic | 类型 | 频率 | 发布者 | 消费者 |
|---|---|---|---|---|
| `/robot_status` | `robot_msgs/RobotStatus` | 1 Hz | system_monitor | 行为树、RViz 叠加层、外部监控 |

## 3. QoS 策略

| 配置 | Durability | Reliability | 适用场景 |
|---|---|---|---|
| `SENSOR_DATA` | VOLATILE | BEST_EFFORT | 相机图像、点云（高吞吐、容忍丢帧） |
| `SYSTEM_DEFAULT` | VOLATILE | RELIABLE | 大多数 Topic — 里程计、路径、cmd_vel |
| `TRANSIENT_LOCAL` | TRANSIENT_LOCAL | RELIABLE | `/map`、`/tf_static`（后加入者需要历史） |

## 4. Topic 调试命令

```bash
# 列出所有活跃 topic
ros2 topic list

# 检查 topic 发布频率
ros2 topic hz /camera/depth/color/points

# 检查 topic 带宽
ros2 topic bw /camera/depth/color/points

# 查看单条消息
ros2 topic echo /robot_status --once

# 查看消息定义
ros2 interface show robot_msgs/msg/RobotStatus

# 查看 topic 详情（发布者、订阅者、QoS）
ros2 topic info /cmd_vel --verbose

# 查找哪些节点在某个 topic 上通信
ros2 topic info /tf
```

## 5. 数据录制过滤

```bash
# 仅录制感知相关 topic
ros2 bag record \
  /camera/infra1/image_rect_raw \
  /camera/infra2/image_rect_raw \
  /visual_slam/tracking/odometry \
  /tf /tf_static \
  -o data/bags/perception_test

# 录制所有 topic 排除点云（节省磁盘）
ros2 bag record -a \
  --exclude '/camera/depth/color/points' \
  -o data/bags/session
```
