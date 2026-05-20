# Topic Flow & Data Pipeline

> Topic 发布链、消息类型、QoS 配置

---

## 1. Topic Data Flow

```mermaid
graph LR
    subgraph INPUT["Sensor Input"]
        CAM_COLOR["/camera/color/image_raw<br/>sensor_msgs/Image"]
        CAM_DEPTH["/camera/depth/image_rect_raw<br/>sensor_msgs/Image"]
        CAM_CINFO["/camera/depth/camera_info<br/>sensor_msgs/CameraInfo"]
        CAM_INFRA1["/camera/infra1/image_rect_raw<br/>sensor_msgs/Image"]
        CAM_INFRA2["/camera/infra2/image_rect_raw<br/>sensor_msgs/Image"]
        CAM_POINTS["/camera/depth/color/points<br/>sensor_msgs/PointCloud2"]
        CAM_IMU["/camera/accel/sample<br/>sensor_msgs/Imu"]
    end

    subgraph PERCEPTION["Perception Processing"]
        VSLAM_NODE["visual_slam_node<br/>(Isaac ROS GPU)"]
        NVBLOX_NODE["nvblox_node<br/>(Isaac ROS GPU)"]
    end

    subgraph SLAM_OUT["SLAM Output"]
        VSLAM_ODOM["/visual_slam/tracking/odometry<br/>nav_msgs/Odometry"]
        VSLAM_PATH["/visual_slam/tracking/vo_pose<br/>geometry_msgs/PoseStamped"]
    end

    subgraph NVBLOX_OUT["Nvblox Output"]
        NV_MESH["/nvblox_node/mesh<br/>visualization_msgs/Marker"]
        NV_MAP["/nvblox_node/map_slice<br/>nav_msgs/OccupancyGrid"]
        NV_ESDF["/nvblox_node/combined_esdf_slice<br/>nav_msgs/OccupancyGrid"]
    end

    subgraph NAV2["Nav2 Processing"]
        COSTMAP["costmap_2d"]
        PLANNER["planner_server"]
        CONTROLLER["controller_server<br/>(MPPI)"]
    end

    subgraph NAV_OUT["Nav2 Output"]
        PLAN["/plan<br/>nav_msgs/Path"]
        LOCAL_PLAN["/local_plan<br/>nav_msgs/Path"]
        CMD_VEL["/cmd_vel<br/>geometry_msgs/Twist"]
    end

    subgraph CTRL["Control"]
        MOTOR["robot_controller"]
    end

    subgraph TOOLS["Tools"]
        MONITOR["system_monitor"]
    end

    subgraph STATUS["Status"]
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
    MONITOR --> ROBOT_STAT
```

## 2. Complete Topic Catalog

### 2.1 Camera Topics (published by `camera_driver` / `realsense2_camera`)

| Topic | Type | QoS | Rate | Consumer |
|---|---|---|---|---|
| `/camera/color/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | RViz, recording |
| `/camera/depth/image_rect_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Nvblox |
| `/camera/depth/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Nvblox |
| `/camera/depth/color/points` | `sensor_msgs/PointCloud2` | SENSOR_DATA | 30 Hz | Nav2 costmap |
| `/camera/infra1/image_rect_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Visual SLAM (left) |
| `/camera/infra2/image_rect_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Visual SLAM (right) |
| `/camera/accel/sample` | `sensor_msgs/Imu` | SENSOR_DATA | 200 Hz | Visual SLAM |

### 2.2 Visual SLAM Topics (published by `visual_slam_node`)

| Topic | Type | Rate | Consumer |
|---|---|---|---|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | ~30 Hz | Nav2, Nvblox, TF |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | ~30 Hz | RViz, recording |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | ALL modules |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | ALL modules |

### 2.3 Nvblox Topics (published by `nvblox_node`)

| Topic | Type | Rate | Consumer |
|---|---|---|---|
| `/nvblox_node/mesh` | `visualization_msgs/Marker` | ~5 Hz | RViz (3D viz) |
| `/nvblox_node/map_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2 global costmap |
| `/nvblox_node/combined_esdf_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2, RViz |

### 2.4 Nav2 Topics

| Topic | Type | Rate | Publisher | Consumer |
|---|---|---|---|---|
| `/map` | `nav_msgs/OccupancyGrid` | latch | SLAM Toolbox / map_server | Nav2 costmap, RViz |
| `/odom` | `nav_msgs/Odometry` | ~30 Hz | VSLAM / wheel odom | Nav2, TF |
| `/plan` | `nav_msgs/Path` | on compute | planner_server | controller_server, RViz |
| `/local_plan` | `nav_msgs/Path` | 20 Hz | controller_server (MPPI) | RViz |
| `/cmd_vel` | `geometry_msgs/Twist` | 20 Hz | controller_server | robot_controller |
| `/local_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 2 Hz | costmap_2d | RViz |
| `/global_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 0.5 Hz | costmap_2d | RViz |
| `/scan` | `sensor_msgs/LaserScan` | 10 Hz | depth→scan node | AMCL, costmap |

### 2.5 Robot Status

| Topic | Type | Rate | Publisher | Consumer |
|---|---|---|---|---|
| `/robot_status` | `robot_msgs/RobotStatus` | 1 Hz | system_monitor | Behavior tree, RViz overlay, external monitor |

## 3. QoS Profile Strategy

| Profile | Durability | Reliability | Use Case |
|---|---|---|---|
| `SENSOR_DATA` | VOLATILE | BEST_EFFORT | Camera images, pointclouds (high-throughput, loss-tolerant) |
| `SYSTEM_DEFAULT` | VOLATILE | RELIABLE | Most topics — odometry, paths, cmd_vel |
| `TRANSIENT_LOCAL` | TRANSIENT_LOCAL | RELIABLE | `/map`, `/tf_static` (late joiners need history) |

## 4. Topic Debugging Commands

```bash
# List all live topics
ros2 topic list

# Check topic publishing rate
ros2 topic hz /camera/depth/color/points

# Check topic bandwidth
ros2 topic bw /camera/depth/color/points

# View one message
ros2 topic echo /robot_status --once

# View message definition
ros2 interface show robot_msgs/msg/RobotStatus

# Check topic info (publishers, subscribers, QoS)
ros2 topic info /cmd_vel --verbose

# Find which nodes are communicating on a topic
ros2 topic info /tf
```

## 5. Data Recording Filter

```bash
# Record only perception topics
ros2 bag record \
  /camera/infra1/image_rect_raw \
  /camera/infra2/image_rect_raw \
  /visual_slam/tracking/odometry \
  /tf /tf_static \
  -o data/bags/perception_test

# Record everything except pointclouds (save disk)
ros2 bag record -a \
  --exclude '/camera/depth/color/points' \
  -o data/bags/session
```
