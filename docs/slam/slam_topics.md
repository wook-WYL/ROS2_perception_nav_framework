# VSLAM Topic Flow — Gemini 335L to Isaac ROS Visual SLAM

## Input Topics (Camera → VSLAM)

| Gemini 335L Topic | Type | VSLAM Topic | Notes |
|---|---|---|---|
| `/camera/left_ir/image_raw` | `sensor_msgs/Image` (mono8, 848×480) | `/visual_slam/image_0` | HW-rectified, D=0 |
| `/camera/left_ir/camera_info` | `sensor_msgs/CameraInfo` | `/visual_slam/camera_info_0` | plumb_bob, fx=414.15 |
| `/camera/right_ir/image_raw` | `sensor_msgs/Image` (mono8, 848×480) | `/visual_slam/image_1` | HW-rectified, D=0 |
| `/camera/right_ir/camera_info` | `sensor_msgs/CameraInfo` | `/visual_slam/camera_info_1` | P[3]=-39.41 |

## Output Topics (VSLAM → System)

| Topic | Type | Rate | Description |
|---|---|---|---|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | 30 Hz | Stereo VIO pose + velocity |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | 30 Hz | Raw visual odometry pose |
| `/visual_slam/tracking/vo_pose_covariance` | `geometry_msgs/PoseWithCovarianceStamped` | 30 Hz | VO pose with covariance |
| `/visual_slam/tracking/vo_path` | `nav_msgs/Path` | ~2 Hz | VO trajectory |
| `/visual_slam/tracking/slam_path` | `nav_msgs/Path` | ~2 Hz | SLAM trajectory (if localization enabled) |
| `/visual_slam/status` | `isaac_ros_visual_slam_interfaces/VisualSlamStatus` | On change | Tracking state |
| `/visual_slam/initial_pose` | `geometry_msgs/PoseWithCovarianceStamped` | — | Input: set initial pose |

## Visualization Topics

| Topic | Type | Description |
|---|---|---|
| `/visual_slam/vis/landmarks_cloud` | `sensor_msgs/PointCloud2` | 3D landmarks |
| `/visual_slam/vis/observations_cloud` | `sensor_msgs/PointCloud2` | Feature observations |
| `/visual_slam/vis/gravity` | `visualization_msgs/Marker` | Gravity vector |
| `/visual_slam/vis/velocity` | `visualization_msgs/Marker` | Velocity vector |
| `/visual_slam/vis/slam_odometry` | `nav_msgs/Odometry` | Odometry for RViz |
| `/visual_slam/vis/pose_graph_nodes` | `visualization_msgs/MarkerArray` | Pose graph |
| `/visual_slam/vis/pose_graph_edges` | `visualization_msgs/MarkerArray` | Pose graph edges |
| `/visual_slam/vis/localizer` | `visualization_msgs/Marker` | Localizer status |

## TF Transforms Published by VSLAM

| Transform | Rate | Description |
|---|---|---|
| `map → odom` | 30 Hz | World to odom (identity at start, updated on loop closure) |
| `odom → base_link` | 30 Hz | Continuous VIO pose estimate |

## Camera Info Details

### Left IR CameraInfo
```
frame_id: camera_left_ir_optical_frame
width: 848, height: 480
distortion_model: plumb_bob (D = all zeros — HW-rectified)
K: [414.15, 0, 420.69, 0, 414.15, 237.68, 0, 0, 1]
R: identity (already rectified)
P: [414.15, 0, 420.69, 0, 0, 414.15, 237.68, 0, 0, 0, 1, 0]
```

### Right IR CameraInfo
```
frame_id: camera_right_ir_optical_frame
width: 848, height: 480
distortion_model: plumb_bob (D = all zeros — HW-rectified)
K: [414.15, 0, 420.69, 0, 414.15, 237.68, 0, 0, 1]
R: identity (already rectified)
P: [414.15, 0, 420.69, -39.41, 0, 414.15, 237.68, 0, 0, 0, 1, 0]
```

### Stereo Baseline
```
Baseline = |P_right[3]| / K[0] = 39.41 / 414.15 = 0.0952 m = 95.2 mm
TF: camera_left_ir_frame → camera_right_ir_frame: y = -0.0951547 m
```

## Image Encoding

Gemini 335L IR streams publish `mono8` encoding at 848×480 @ 30 fps.
Isaac ROS Visual SLAM accepts `mono8` directly (verified compatible).

## Nitros Transport

Isaac ROS Visual SLAM uses Nitros (GPU-accelerated image transport).
Topics `/camera/left_ir/image_raw/nitros` and `/camera/right_ir/image_raw/nitros`
are automatically created by Nitros subscribers for zero-copy GPU transfer.
