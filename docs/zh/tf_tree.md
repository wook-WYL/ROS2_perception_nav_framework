# TF 坐标变换树

> REP-105 合规的 TF 树、发布者、变换关系

---

## 1. TF 树图

```mermaid
graph TB
    MAP["map<br/>（世界固定）<br/>发布者：VSLAM 或 AMCL"]
    ODOM["odom<br/>（里程计漂移）<br/>发布者：VSLAM VIO 或轮式"]
    BASE_FP["base_footprint<br/>（地面投影）<br/>发布者：robot_state_publisher"]
    BASE_LINK["base_link<br/>（机器人中心）<br/>发布者：robot_state_publisher"]

    CAM_LINK["camera_link<br/>静态：base_link→camera"]
    CAM_DEPTH["camera_depth_frame<br/>静态：camera_link→depth"]
    CAM_COLOR["camera_color_frame<br/>静态：camera_link→color"]
    CAM_IR1["camera_infra1_frame<br/>静态：camera_link→infra1"]
    CAM_IR2["camera_infra2_frame<br/>静态：camera_link→infra2"]
    CAM_ACCEL["camera_accel_frame<br/>静态：camera_link→accel"]
    CAM_GYRO["camera_gyro_frame<br/>静态：camera_link→gyro"]
    IMU_LINK["imu_link<br/>静态：base_link→imu"]

    MAP -->|"漂移修正<br/>慢更新"| ODOM
    ODOM -->|"连续<br/>快更新"| BASE_FP
    BASE_FP -->|"z 偏移"| BASE_LINK
    BASE_LINK -->|"x:0.1, z:0.35"| CAM_LINK
    CAM_LINK --> CAM_DEPTH
    CAM_LINK --> CAM_COLOR
    CAM_LINK --> CAM_IR1
    CAM_LINK --> CAM_IR2
    CAM_LINK --> CAM_ACCEL
    CAM_LINK --> CAM_GYRO
    BASE_LINK -->|"z:0.1"| IMU_LINK
```

## 2. 坐标系定义

### 2.1 根坐标系

| 坐标系 | 父节点 | 类型 | 发布者 | 频率 | 说明 |
|---|---|---|---|---|---|
| `map` | （根） | 世界固定 | `visual_slam_node` 或 `amcl` | ~1-10 Hz | 全局参考系 |
| `odom` | `map` | 里程计漂移 | `visual_slam_node` 或轮式里程计 | ~30 Hz | 里程计坐标系 |
| `base_footprint` | `odom` | 机器人 | `robot_state_publisher` | TF | 地面投影 |
| `base_link` | `base_footprint` | 机器人中心 | `robot_state_publisher` | TF | 机器人本体原点 |

### 2.2 传感器坐标系

| 坐标系 | 父节点 | 平移 (x,y,z) | 旋转 (r,p,y) | 发布者 |
|---|---|---|---|---|
| `camera_link` | `base_link` | `(0.1, 0, 0.35)` | `(0, 0, 0)` | static_transform_publisher |
| `camera_depth_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_color_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_infra1_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_infra2_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_accel_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `camera_gyro_frame` | `camera_link` | `(0, 0, 0)` | `(0, 0, 0)` | realsense2_camera |
| `imu_link` | `base_link` | `(0, 0, 0.1)` | `(0, 0, 0)` | static_transform_publisher |

## 3. TF 发布者

### 当前活跃发布者

| 发布者 | 变换 | 频率 | 来源 |
|---|---|---|---|
| Visual SLAM | `map` → `odom` | ~1 Hz | VIO + 回环检测修正 |
| Visual SLAM | `odom` → `base_link` | ~30 Hz | VIO 位姿估计 |
| `sensors_bringup.launch.py` | `base_link` → `camera_link` | 静态 | 静态变换 |
| `sensors_bringup.launch.py` | `camera_link` → `imu_link` | 静态 | 静态变换 |
| `realsense2_camera_node` | `camera_link` → `camera_*_frame` | 30 Hz | 设备标定 |

## 4. REP-105 合规说明

```
REP-105 标准:
  map → odom → base_link → sensor_frames

我们的实现:
  map:     重力对齐、世界固定（来自 VSLAM 回环检测或 AMCL）
  odom:    连续、随时间漂移（来自 VSLAM VIO 或轮式编码器）
  base_link: 机器人质心

  关键规则: map→odom 变换可跳跃（修正），odom→base_link 必须平滑
```

## 5. 标定工作流

```bash
# 1. 验证静态变换
ros2 run tf2_ros tf2_echo base_link camera_link
# 期望输出: Translation: [0.100, 0.000, 0.350]

# 2. 验证动态变换
ros2 run tf2_ros tf2_echo map base_link
# 应以 ~30 Hz 更新

# 3. 检查完整 TF 树
make tf-tree
# 生成 frames.pdf 可视化

# 4. 监控 TF 频率
ros2 topic hz /tf

# 5. 监控 TF 错误（延迟/缺失变换）
ros2 run tf2_ros tf2_monitor
```

## 6. 自定义传感器安装位置

编辑 [config/robot/robot_params.yaml](../config/robot/robot_params.yaml):

```yaml
robot:
  sensors:
    - id: "realsense_front"
      type: "rgbd_stereo"
      pose: { x: 0.1, y: 0.0, z: 0.35, roll: 0.0, pitch: 0.0, yaw: 0.0 }
      child_frame: "camera_link"
```

同步更新 [launch/drivers/sensors_bringup.launch.py](../launch/drivers/sensors_bringup.launch.py):

```python
camera_tf = Node(
    package="tf2_ros",
    executable="static_transform_publisher",
    arguments=["0.1", "0", "0.35", "0", "0", "0", "1",   # x y z r p y w
               "base_link", "camera_link"],
)
```

## 7. 未来 TF 扩展

```
map
 └── odom
       └── base_footprint
             └── base_link
                   ├── camera_link          （当前）
                   │     └── ... (infra1/2、depth、color、accel、gyro)
                   ├── camera_rear_link     （未来：后摄像头）
                   ├── lidar_link           （未来：LiDAR）
                   ├── imu_link             （当前）
                   └── arm_base_link        （未来：机械臂）
                         └── arm_link_1
                               └── arm_link_2
                                     └── gripper_link
```
