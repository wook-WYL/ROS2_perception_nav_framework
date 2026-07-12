---
status: current
last_verified: 2026-07-09
verified_against: config/camera/gemini335l_params.yaml + launch/drivers/sensors_bringup.launch.py
---

# TF Coordinate Frame Tree

> REP-105 合规的 TF 树、发布者、变换关系

---

## 1. TF Tree Diagram

```mermaid
graph TB
    MAP["map<br/>(world fixed)<br/>Publisher: Visual SLAM"]
    ODOM["odom<br/>(odometry drift)<br/>Publisher: Visual SLAM VIO"]
    BASE_FP["base_footprint<br/>(ground projection)"]
    BASE_LINK["base_link<br/>(robot center)<br/>Publisher: static_transform_publisher"]

    CAM_LINK["camera_link<br/>Static: base_link→camera<br/>x=0.15, z=0.35"]
    CAM_DEPTH["camera_depth_optical_frame<br/>Publisher: orbbec_camera"]
    CAM_COLOR["camera_color_optical_frame<br/>Publisher: orbbec_camera"]
    CAM_IR1["camera_left_ir_optical_frame<br/>Publisher: orbbec_camera"]
    CAM_IR2["camera_right_ir_optical_frame<br/>Publisher: orbbec_camera"]
    CAM_ACCEL["camera_accel_optical_frame<br/>Publisher: orbbec_camera"]
    CAM_GYRO["camera_gyro_optical_frame<br/>Publisher: orbbec_camera"]
    IMU_LINK["imu_link<br/>Static: base_link→imu<br/>z=0.1"]

    MAP -->|"drift-corrected<br/>slow update (~1 Hz)"| ODOM
    ODOM -->|"continuous<br/>fast update (~30 Hz)"| BASE_FP
    BASE_FP -->|"z offset"| BASE_LINK
    BASE_LINK -->|"x:0.15, z:0.35"| CAM_LINK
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
|-------|--------|------|-----------|------|-------------|
| `map` | (root) | world fixed | `visual_slam_node` | ~1 Hz | Global reference frame |
| `odom` | `map` | odom drift | `visual_slam_node` | ~30 Hz | Odometry frame |
| `base_footprint` | `odom` | robot | (future: robot_state_publisher) | — | Base projected to ground |
| `base_link` | `base_footprint` | robot center | (future: robot_state_publisher) | — | Robot body origin |

### 2.2 Sensor Frames (Gemini 335L)

| Frame | Parent | Translation (x,y,z) | Publisher |
|-------|--------|---------------------|-----------|
| `camera_link` | `base_link` | `(0.15, 0, 0.35)` | `static_transform_publisher` (in sensors_bringup) |
| `camera_depth_optical_frame` | `camera_link` | from device calibration | `orbbec_camera_node` |
| `camera_color_optical_frame` | `camera_link` | from device calibration | `orbbec_camera_node` |
| `camera_left_ir_optical_frame` | `camera_link` | from device calibration | `orbbec_camera_node` |
| `camera_right_ir_optical_frame` | `camera_link` | from device calibration | `orbbec_camera_node` |
| `camera_accel_optical_frame` | `camera_link` | from device calibration | `orbbec_camera_node` |
| `camera_gyro_optical_frame` | `camera_link` | from device calibration | `orbbec_camera_node` |
| `imu_link` | `base_link` | `(0, 0, 0.1)` | `static_transform_publisher` |

## 3. TF Publishers

### Active Publishers

| Publisher | Transform | Rate | Source |
|-----------|-----------|------|--------|
| Visual SLAM | `map` → `odom` | ~1 Hz | VIO + loop closure correction |
| Visual SLAM | `odom` → `base_link` | ~30 Hz | VIO pose estimate |
| `sensors_bringup.launch.py` | `base_link` → `camera_link` | static | Static transform (x=0.15, z=0.35) |
| `orbbec_camera_node` | `camera_link` → `camera_*_optical_frame` | 30 Hz | Device calibration |

### Future Publishers

| Publisher | Transform | When |
|-----------|-----------|------|
| Wheel odometry | `odom` → `base_link` | When using dead reckoning |
| AMCL | `map` → `odom` | When using known map |
| robot_state_publisher | `base_link` → `base_footprint` | With URDF model |
| LiDAR driver | `base_link` → `lidar_link` | When LiDAR added |

## 4. REP-105 Compliance

```
REP-105 Standard:
  map → odom → base_link → sensor_frames

Our Implementation:
  map:     Gravity-aligned, world-fixed (from Visual SLAM loop closure)
  odom:    Continuous, drifts over time (from Visual SLAM VIO)
  base_link: Robot center of mass

  Key Rule: map→odom transform can jump (correction), odom→base_link must be smooth
```

## 5. Calibration Workflow

```bash
# 1. Verify static transforms
ros2 run tf2_ros tf2_echo base_link camera_link
# Expected: Translation: [0.150, 0.000, 0.350]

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
    - id: "gemini335l_front"
      type: "rgbd_stereo"
      pose: { x: 0.15, y: 0.0, z: 0.35, roll: 0.0, pitch: 0.0, yaw: 0.0 }
      child_frame: "camera_link"
```

The static TF is published in [launch/drivers/sensors_bringup.launch.py](../launch/drivers/sensors_bringup.launch.py):

```python
orbbec_tf = Node(
    package="tf2_ros",
    executable="static_transform_publisher",
    name="camera_base_tf",
    arguments=["--x", "0.15", "--y", "0.0", "--z", "0.35",
               "--roll", "0.0", "--pitch", "0.0", "--yaw", "0.0",
               "--frame-id", "base_link",
               "--child-frame-id", "camera_link"],
)
```

## 7. Future TF Expansions

```
map
 └── odom
       └── base_footprint
             └── base_link
                   ├── camera_link          (current — Gemini 335L)
                   │     └── ... (depth, color, ir1/2, accel, gyro)
                   ├── camera_rear_link     (future: rear camera)
                   ├── lidar_link           (future: LiDAR)
                   ├── imu_link             (current)
                   └── arm_base_link        (future: robotic arm)
```
