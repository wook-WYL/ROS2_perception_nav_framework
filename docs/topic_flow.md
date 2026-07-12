---
status: current
last_verified: 2026-07-09
verified_against: config/camera/gemini335l_params.yaml + launch/navigation/navigation_pipeline.launch.py + src/navigation/costmap_bridge/costmap_bridge/map_bridge.py
---

# Topic Flow & Data Pipeline

> Topic 发布链、消息类型、QoS 配置

---

## 1. Topic Data Flow

```mermaid
graph LR
    subgraph HOST["HOST: Camera"]
        CAM_IR1["/camera/left_ir/image_raw<br/>sensor_msgs/Image"]
        CAM_IR2["/camera/right_ir/image_raw<br/>sensor_msgs/Image"]
        CAM_DEPTH["/camera/depth/image_raw<br/>sensor_msgs/Image"]
        CAM_CINFO["/camera/depth/camera_info<br/>sensor_msgs/CameraInfo"]
        CAM_POINTS["/camera/depth/points<br/>sensor_msgs/PointCloud2"]
        CAM_IMU["/camera/accel/sample<br/>sensor_msgs/Imu"]
    end

    subgraph DOCKER["Docker: Perception"]
        VSLAM_NODE["visual_slam_node<br/>(Isaac ROS GPU)"]
        NVBLOX_NODE["nvblox_node<br/>(Isaac ROS GPU)"]
    end

    subgraph SLAM_OUT["SLAM Output"]
        VSLAM_ODOM["/visual_slam/tracking/odometry<br/>nav_msgs/Odometry"]
    end

    subgraph NVBLOX_OUT["Nvblox Output"]
        NV_MAP["/nvblox_node/map_slice<br/>nav_msgs/OccupancyGrid"]
        NV_MESH["/nvblox_node/mesh<br/>visualization_msgs/Marker"]
    end

    subgraph BRIDGE["Costmap Bridge"]
        MAP_BRIDGE["map_bridge<br/>QoS relay"]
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

## 2. Complete Topic Catalog

### 2.1 Camera Topics (HOST — published by `orbbec_camera_node`)

| Topic | Type | QoS | Rate | Consumer |
|-------|------|-----|------|----------|
| `/camera/left_ir/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Visual SLAM (left stereo) |
| `/camera/left_ir/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Visual SLAM |
| `/camera/right_ir/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Visual SLAM (right stereo) |
| `/camera/right_ir/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Visual SLAM |
| `/camera/depth/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | Nvblox |
| `/camera/depth/camera_info` | `sensor_msgs/CameraInfo` | SENSOR_DATA | latch | Nvblox |
| `/camera/depth/points` | `sensor_msgs/PointCloud2` | SENSOR_DATA | 30 Hz | Nav2 local costmap |
| `/camera/color/image_raw` | `sensor_msgs/Image` | SENSOR_DATA | 30 Hz | RViz, recording |
| `/camera/accel/sample` | `sensor_msgs/Imu` | SENSOR_DATA | 200 Hz | Visual SLAM (optional) |

### 2.2 Visual SLAM Topics (Docker — published by `visual_slam_node`)

| Topic | Type | Rate | Consumer |
|-------|------|------|----------|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | ~30 Hz | Nav2, Nvblox |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | ~30 Hz | RViz, recording |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | ALL modules |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | ALL modules |

### 2.3 Nvblox Topics (Docker — published by `nvblox_node`)

| Topic | Type | Rate | Consumer |
|-------|------|------|----------|
| `/nvblox_node/map_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | costmap_bridge → Nav2 global costmap |
| `/nvblox_node/combined_esdf_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2, RViz |
| `/nvblox_node/mesh` | `visualization_msgs/Marker` | ~5 Hz | RViz (3D viz) |

### 2.4 Costmap Bridge Topics (Docker — published by `map_bridge`)

| Topic | Type | Rate | Consumer |
|-------|------|------|----------|
| `/map` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2 global costmap (TRANSIENT_LOCAL QoS) |

### 2.5 Nav2 Topics (Docker)

| Topic | Type | Rate | Publisher | Consumer |
|-------|------|------|-----------|----------|
| `/plan` | `nav_msgs/Path` | on compute | planner_server | controller_server, RViz |
| `/local_plan` | `nav_msgs/Path` | 20 Hz | controller_server (MPPI) | RViz |
| `/cmd_vel` | `geometry_msgs/Twist` | 20 Hz | velocity_smoother | robot_controller |
| `/global_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 0.5 Hz | global_costmap | RViz |
| `/local_costmap/costmap_raw` | `nav_msgs/OccupancyGrid` | 2 Hz | local_costmap | RViz |

### 2.6 Robot Status

| Topic | Type | Rate | Publisher | Consumer |
|-------|------|------|-----------|----------|
| `/robot_status` | `robot_msgs/RobotStatus` | 1 Hz | system_monitor | Behavior tree, RViz overlay |

## 3. QoS Profile Strategy

| Profile | Durability | Reliability | Use Case |
|---------|-----------|-------------|----------|
| `SENSOR_DATA` | VOLATILE | BEST_EFFORT | Camera images, pointclouds (high-throughput, loss-tolerant) |
| `SYSTEM_DEFAULT` | VOLATILE | RELIABLE | Most topics — odometry, paths, cmd_vel |
| `TRANSIENT_LOCAL` | TRANSIENT_LOCAL | RELIABLE | `/map` (from costmap_bridge — late joiners need history) |

## 4. Critical Topic Dependency Chain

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

## 5. Data Recording Filter

```bash
# Record perception pipeline
ros2 bag record \
  /camera/left_ir/image_raw \
  /camera/right_ir/image_raw \
  /camera/depth/image_raw \
  /visual_slam/tracking/odometry \
  /nvblox_node/map_slice \
  /tf /tf_static \
  -o data/bags/perception_test

# Record navigation pipeline
ros2 bag record \
  /map /plan /local_plan /cmd_vel \
  /global_costmap/costmap_raw \
  /local_costmap/costmap_raw \
  -o data/bags/navigation_test

# Record everything except heavy pointclouds
ros2 bag record -a \
  --exclude '/camera/depth/points' \
  -o data/bags/session
```

## 6. Topic Debugging Commands

```bash
# List all live topics
ros2 topic list

# Check publishing rate
ros2 topic hz /camera/depth/points

# Check bandwidth
ros2 topic bw /camera/depth/points

# View one message
ros2 topic echo /robot_status --once

# View message definition
ros2 interface show robot_msgs/msg/RobotStatus

# Check topic info (publishers, subscribers, QoS)
ros2 topic info /map --verbose

# Find communicating nodes on a topic
ros2 topic info /tf
```
