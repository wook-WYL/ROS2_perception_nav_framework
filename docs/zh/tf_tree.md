---
status: current
last_verified: 2026-07-09
verified_against: config/camera/gemini335l_params.yaml + launch/drivers/sensors_bringup.launch.py
translated_from: docs/tf_tree.md
translated_date: 2026-07-09
---

# TF 坐标帧树

> REP-105 合规的 TF 树、发布者、变换关系

---

## 1. TF 树图

```mermaid
graph TB
    MAP["map<br/>（世界固定）<br/>发布者: Visual SLAM"]
    ODOM["odom<br/>（里程计漂移）<br/>发布者: Visual SLAM VIO"]
    BASE_FP["base_footprint<br/>（地面投影）"]
    BASE_LINK["base_link<br/>（机器人中心）<br/>发布者: static_transform_publisher"]

    CAM_LINK["camera_link<br/>静态: base_link→camera<br/>x=0.15, z=0.35"]
    CAM_DEPTH["camera_depth_optical_frame<br/>发布者: orbbec_camera"]
    CAM_COLOR["camera_color_optical_frame<br/>发布者: orbbec_camera"]
    CAM_IR1["camera_left_ir_optical_frame<br/>发布者: orbbec_camera"]
    CAM_IR2["camera_right_ir_optical_frame<br/>发布者: orbbec_camera"]
    CAM_ACCEL["camera_accel_optical_frame<br/>发布者: orbbec_camera"]
    CAM_GYRO["camera_gyro_optical_frame<br/>发布者: orbbec_camera"]
    IMU_LINK["imu_link<br/>静态: base_link→imu<br/>z=0.1"]

    MAP -->|"漂移校正<br/>慢速更新 (~1 Hz)"| ODOM
    ODOM -->|"连续<br/>快速更新 (~30 Hz)"| BASE_FP
    BASE_FP -->|"z 偏移"| BASE_LINK
    BASE_LINK -->|"x:0.15, z:0.35"| CAM_LINK
    CAM_LINK --> CAM_DEPTH
    CAM_LINK --> CAM_COLOR
    CAM_LINK --> CAM_IR1
    CAM_LINK --> CAM_IR2
    CAM_LINK --> CAM_ACCEL
    CAM_LINK --> CAM_GYRO
    BASE_LINK -->|"z:0.1"| IMU_LINK
```

## 2. 帧定义

### 2.1 根帧

| 帧 | 父帧 | 类型 | 发布者 | 频率 | 描述 |
|-------|--------|------|-----------|------|-------------|
| `map` | （根） | 世界固定 | `visual_slam_node` | ~1 Hz | 全局参考坐标系 |
| `odom` | `map` | 里程计漂移 | `visual_slam_node` | ~30 Hz | 里程计坐标系 |
| `base_footprint` | `odom` | 机器人 | （未来: robot_state_publisher） | — | 底盘地面投影 |
| `base_link` | `base_footprint` | 机器人中心 | （未来: robot_state_publisher） | — | 机器人本体原点 |

### 2.2 传感器帧（Gemini 335L）

| 帧 | 父帧 | 平移 (x,y,z) | 发布者 |
|-------|--------|---------------------|-----------|
| `camera_link` | `base_link` | `(0.15, 0, 0.35)` | `static_transform_publisher`（在 sensors_bringup 中） |
| `camera_depth_optical_frame` | `camera_link` | 来自设备标定 | `orbbec_camera_node` |
| `camera_color_optical_frame` | `camera_link` | 来自设备标定 | `orbbec_camera_node` |
| `camera_left_ir_optical_frame` | `camera_link` | 来自设备标定 | `orbbec_camera_node` |
| `camera_right_ir_optical_frame` | `camera_link` | 来自设备标定 | `orbbec_camera_node` |
| `camera_accel_optical_frame` | `camera_link` | 来自设备标定 | `orbbec_camera_node` |
| `camera_gyro_optical_frame` | `camera_link` | 来自设备标定 | `orbbec_camera_node` |
| `imu_link` | `base_link` | `(0, 0, 0.1)` | `static_transform_publisher` |

## 3. TF 发布者

### 当前活跃发布者

| 发布者 | 变换 | 频率 | 来源 |
|-----------|-----------|------|--------|
| Visual SLAM | `map` → `odom` | ~1 Hz | VIO + 回环校正 |
| Visual SLAM | `odom` → `base_link` | ~30 Hz | VIO 位姿估计 |
| `sensors_bringup.launch.py` | `base_link` → `camera_link` | 静态 | 静态变换 (x=0.15, z=0.35) |
| `orbbec_camera_node` | `camera_link` → `camera_*_optical_frame` | 30 Hz | 设备标定 |

### 未来发布者

| 发布者 | 变换 | 启用条件 |
|-----------|-----------|------|
| 轮式里程计 | `odom` → `base_link` | 使用航位推算时 |
| AMCL | `map` → `odom` | 使用已知地图时 |
| robot_state_publisher | `base_link` → `base_footprint` | 有 URDF 模型时 |
| LiDAR 驱动 | `base_link` → `lidar_link` | 添加 LiDAR 时 |

## 4. REP-105 合规性

```
REP-105 标准:
  map → odom → base_link → sensor_frames

我们的实现:
  map:     重力对齐，世界固定（来自 Visual SLAM 回环检测）
  odom:    连续，随时间漂移（来自 Visual SLAM VIO）
  base_link: 机器人质心

  关键规则: map→odom 可跳变（校正），odom→base_link 必须平滑
```

## 5. 标定工作流

```bash
# 1. 验证静态变换
ros2 run tf2_ros tf2_echo base_link camera_link
# 预期: Translation: [0.150, 0.000, 0.350]

# 2. 验证动态变换
ros2 run tf2_ros tf2_echo map base_link
# 应以 ~30 Hz 频率更新

# 3. 检查完整 TF 树
make tf-tree
# 打开 frames.pdf 以查看完整 TF 树可视化

# 4. 监控 TF 频率
ros2 topic hz /tf

# 5. 监控 TF 错误（延迟/缺失变换）
ros2 run tf2_ros tf2_monitor
```

## 6. 自定义传感器安装位置

编辑 [config/robot/robot_params.yaml](../config/robot/robot_params.yaml)：

```yaml
robot:
  sensors:
    - id: "gemini335l_front"
      type: "rgbd_stereo"
      pose: { x: 0.15, y: 0.0, z: 0.35, roll: 0.0, pitch: 0.0, yaw: 0.0 }
      child_frame: "camera_link"
```

静态 TF 在 [launch/drivers/sensors_bringup.launch.py](../launch/drivers/sensors_bringup.launch.py) 中发布：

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

## 7. 未来 TF 扩展

```
map
 └── odom
       └── base_footprint
             └── base_link
                   ├── camera_link          （当前 — Gemini 335L）
                   │     └── ... (depth, color, ir1/2, accel, gyro)
                   ├── camera_rear_link     （未来: 后置相机）
                   ├── lidar_link           （未来: LiDAR）
                   ├── imu_link             （当前）
                   └── arm_base_link        （未来: 机械臂）
```
