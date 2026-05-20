# VSLAM Topic 数据流 — Gemini 335L 到 Isaac ROS Visual SLAM

## 输入 Topic（相机 → VSLAM）

| Gemini 335L Topic | 类型 | VSLAM Topic | 说明 |
|---|---|---|---|
| `/camera/left_ir/image_raw` | `sensor_msgs/Image` (mono8, 848×480) | `/visual_slam/image_0` | 硬件矫正，D=0 |
| `/camera/left_ir/camera_info` | `sensor_msgs/CameraInfo` | `/visual_slam/camera_info_0` | plumb_bob, fx=414.15 |
| `/camera/right_ir/image_raw` | `sensor_msgs/Image` (mono8, 848×480) | `/visual_slam/image_1` | 硬件矫正，D=0 |
| `/camera/right_ir/camera_info` | `sensor_msgs/CameraInfo` | `/visual_slam/camera_info_1` | P[3]=-39.41 |

## 输出 Topic（VSLAM → 系统）

| Topic | 类型 | 频率 | 说明 |
|---|---|---|---|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | 30 Hz | 双目 VIO 位姿 + 速度 |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | 30 Hz | 原始视觉里程计位姿 |
| `/visual_slam/tracking/vo_pose_covariance` | `geometry_msgs/PoseWithCovarianceStamped` | 30 Hz | VO 位姿 + 协方差 |
| `/visual_slam/tracking/vo_path` | `nav_msgs/Path` | ~2 Hz | VO 轨迹 |
| `/visual_slam/tracking/slam_path` | `nav_msgs/Path` | ~2 Hz | SLAM 轨迹（需开启定位） |
| `/visual_slam/status` | `isaac_ros_visual_slam_interfaces/VisualSlamStatus` | 状态变化时 | 跟踪状态 |
| `/visual_slam/initial_pose` | `geometry_msgs/PoseWithCovarianceStamped` | — | 输入：设置初始位姿 |

## 可视化 Topic

| Topic | 类型 | 说明 |
|---|---|---|
| `/visual_slam/vis/landmarks_cloud` | `sensor_msgs/PointCloud2` | 3D 路标点云 |
| `/visual_slam/vis/observations_cloud` | `sensor_msgs/PointCloud2` | 特征观测点云 |
| `/visual_slam/vis/gravity` | `visualization_msgs/Marker` | 重力向量 |
| `/visual_slam/vis/velocity` | `visualization_msgs/Marker` | 速度向量 |
| `/visual_slam/vis/slam_odometry` | `nav_msgs/Odometry` | RViz 里程计显示 |
| `/visual_slam/vis/pose_graph_nodes` | `visualization_msgs/MarkerArray` | 位姿图节点 |
| `/visual_slam/vis/pose_graph_edges` | `visualization_msgs/MarkerArray` | 位姿图边 |
| `/visual_slam/vis/localizer` | `visualization_msgs/Marker` | 定位器状态 |

## VSLAM 发布的 TF 变换

| 变换 | 频率 | 说明 |
|---|---|---|
| `map → odom` | 30 Hz | 世界到里程计（初始为单位阵，回环时更新） |
| `odom → base_link` | 30 Hz | 连续 VIO 位姿估计 |

## CameraInfo 详情

### 左红外 CameraInfo
```
frame_id: camera_left_ir_optical_frame
分辨率: 848 × 480
畸变模型: plumb_bob (D 全零 — 硬件矫正)
K: [414.15, 0, 420.69, 0, 414.15, 237.68, 0, 0, 1]
R: 单位阵（已矫正）
P: [414.15, 0, 420.69, 0, 0, 414.15, 237.68, 0, 0, 0, 1, 0]
```

### 右红外 CameraInfo
```
frame_id: camera_right_ir_optical_frame
分辨率: 848 × 480
畸变模型: plumb_bob (D 全零 — 硬件矫正)
K: [414.15, 0, 420.69, 0, 414.15, 237.68, 0, 0, 1]
R: 单位阵（已矫正）
P: [414.15, 0, 420.69, -39.41, 0, 414.15, 237.68, 0, 0, 0, 1, 0]
```

### 双目基线
```
基线 = |P_right[3]| / K[0] = 39.41 / 414.15 = 0.0952 m = 95.2 mm
TF: camera_left_ir_frame → camera_right_ir_frame: y = -0.0951547 m
```

## 图像编码

Gemini 335L 红外流发布 `mono8` 编码，848×480 @ 30 fps。
Isaac ROS Visual SLAM 原生支持 `mono8`（已验证兼容）。

## Nitros 传输

Isaac ROS Visual SLAM 使用 Nitros（GPU 加速图像传输）。
`/camera/left_ir/image_raw/nitros` 和 `/camera/right_ir/image_raw/nitros`
由 Nitros 订阅者自动创建，实现 GPU 零拷贝传输。
