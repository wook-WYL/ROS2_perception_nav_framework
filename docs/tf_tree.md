# TF Coordinate Frame Tree

> REP-105 合规的 TF 树、发布者、变换关系

---

## 1. TF Tree Diagram

```mermaid
graph TB
    MAP["map<br/>(world fixed)<br/>Publisher: VSLAM or AMCL"]
    ODOM["odom<br/>(odometry drift)<br/>Publisher: VSLAM VIO or wheel"]
    BASE_FP["base_footprint<br/>(ground projection)<br/>Publisher: robot_state_publisher"]
    BASE_LINK["base_link<br/>(robot center)<br/>Publisher: robot_state_publisher"]

    CAM_LINK["camera_link<br/>Static: base_link→camera"]
    CAM_DEPTH["camera_depth_frame<br/>Static: camera_link→depth"]
    CAM_COLOR["camera_color_frame<br/>Static: camera_link→color"]
    CAM_IR1["camera_infra1_frame<br/>Static: camera_link→infra1"]
    CAM_IR2["camera_infra2_frame<br/>Static: camera_link→infra2"]
    CAM_ACCEL["camera_accel_frame<br/>Static: camera_link→accel"]
    CAM_GYRO["camera_gyro_frame<br/>Static: camera_link→gyro"]
    IMU_LINK["imu_link<br/>Static: base_link→imu"]

    MAP -->|"drift-corrected<br/>slow update"| ODOM
    ODOM -->|"continuous<br/>fast update"| BASE_FP
    BASE_FP -->|"z offset"| BASE_LINK
    BASE_LINK -->|"x:0.1, z:0.35"| CAM_LINK
    CAM_LINK --> CAM_DEPTH
    CAM_LINK --> CAM_COLOR
    CAM_LINK --> CAM_IR1
    CAM_LINK --> CAM_IR2
    CAM_LINK --> CAM_ACCEL
    CAM_LINK --> CAM_GYRO
    BASE_LINK -->|"z:0.1"| IMU_LINK
```

## 2. Frame Definitions

### 2.1 Root Frames

| Frame | Parent | Type | Publisher | Rate | Description |
|---|---|---|---|---|---|
| `map` | (root) | world fixed | `visual_slam_node` or `amcl` | ~1-10 Hz | Global reference frame |
| `odom` | `map` | odom drift | `visual_slam_node` or wheel odom | ~30 Hz | Odometry frame |
| `base_footprint` | `odom` | robot | `robot_state_publisher` | TF | Base projected to ground |
| `base_link` | `base_footprint` | robot center | `robot_state_publisher` | TF | Robot body origin |

### 2.2 Sensor Frames

| Frame | Parent | Translation (x,y,z) | Rotation (r,p,y) | Publisher |
|---|---|---|---|---|
| `camera_link` | `base_link` | `(0.1, 0, 0.35)` | `(0, 0, 0)` | static_transform_publisher |
| `camera_depth_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_color_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_infra1_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_infra2_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_accel_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_gyro_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `imu_link` | `base_link` | `(0, 0, 0.1)` | `(0, 0, 0)` | static_transform_publisher |

## 3. TF Publishers

### Active Publishers

| Publisher | Transform | Rate | Source |
|---|---|---|---|
| Visual SLAM | `map` → `odom` | ~1 Hz | VIO + loop closure correction |
| Visual SLAM | `odom` → `base_link` | ~30 Hz | VIO pose estimate |
| `sensors_bringup.launch.py` | `base_link` → `camera_link` | static | Static transform |
| `sensors_bringup.launch.py` | `camera_link` → `imu_link` | static | Static transform |
| `realsense2_camera_node` | `camera_link` → `camera_*_frame` | 30 Hz | Device calibration |

### Future Publishers

| Publisher | Transform | When |
|---|---|---|
| Wheel odometry | `odom` → `base_link` | When using dead reckoning |
| AMCL | `map` → `odom` | When using known map |
| robot_state_publisher | `base_link` → `base_footprint` | With URDF model |
| LiDAR driver | `base_link` → `lidar_link` | When LiDAR added |
| Arm controller | `base_link` → `arm_base_link` | When robotic arm added |

## 4. REP-105 Compliance

```
REP-105 Standard:
  map → odom → base_link → sensor_frames

Our Implementation:
  map:     Gravity-aligned, world-fixed (from VSLAM loop closure or AMCL)
  odom:    Continuous, drifts over time (from VSLAM VIO or wheel encoders)
  base_link: Robot center of mass

  Key Rule: map→odom transform can jump (correction), odom→base_link must be smooth
```

## 5. Calibration Workflow

```bash
# 1. Verify static transforms
ros2 run tf2_ros tf2_echo base_link camera_link
# Expected: Translation: [0.100, 0.000, 0.350]

# 2. Verify dynamic transforms
ros2 run tf2_ros tf2_echo map base_link
# Should update at ~30 Hz

# 3. Check full TF tree
make tf-tree
# Opens frames.pdf with full tree visualization

# 4. Monitor TF rate
ros2 topic hz /tf

# 5. Monitor TF errors (late/missing transforms)
ros2 run tf2_ros tf2_monitor
```

## 6. Customizing Sensor Mounting

Edit [config/robot/robot_params.yaml](../config/robot/robot_params.yaml):

```yaml
robot:
  sensors:
    - id: "realsense_front"
      type: "rgbd_stereo"
      pose: { x: 0.1, y: 0.0, z: 0.35, roll: 0.0, pitch: 0.0, yaw: 0.0 }
      child_frame: "camera_link"
```

And update [launch/drivers/sensors_bringup.launch.py](../launch/drivers/sensors_bringup.launch.py):

```python
camera_tf = Node(
    package="tf2_ros",
    executable="static_transform_publisher",
    arguments=["0.1", "0", "0.35", "0", "0", "0", "1",   # x y z r p y w
               "base_link", "camera_link"],
)
```

## 7. Future TF Expansions

```
map
 └── odom
       └── base_footprint
             └── base_link
                   ├── camera_link          (current)
                   │     └── ... (infra1/2, depth, color, accel, gyro)
                   ├── camera_rear_link     (future: rear camera)
                   ├── lidar_link           (future: LiDAR)
                   ├── imu_link             (current)
                   └── arm_base_link        (future: robotic arm)
                         └── arm_link_1
                               └── arm_link_2
                                     └── gripper_link
```
