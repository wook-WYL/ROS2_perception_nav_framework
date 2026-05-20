# VSLAM TF 坐标系树 — REP-105 合规

## 当前 TF 树（已验证）

```
map                           ← 世界固定坐标系，VSLAM 发布
 └── odom                     ← 里程计漂移坐标系，VSLAM 发布 @ 30 Hz
      └── base_link           ← 机器人中心，VSLAM 发布 @ 30 Hz
           └── camera_link    ← 静态 TF (0.15, 0, 0.35)，launch 文件发布
                └── camera_left_ir_frame          ← 驱动发布 @ 30 Hz
                     ├── camera_left_ir_optical_frame   ← 驱动发布 @ 30 Hz
                     ├── camera_right_ir_frame          ← 驱动发布 @ 30 Hz
                     │    └── camera_right_ir_optical_frame  ← 驱动发布 @ 30 Hz
                     ├── camera_accel_frame              ← 驱动发布 @ 30 Hz
                     │    └── camera_accel_optical_frame      ← 驱动发布 @ 30 Hz
                     └── camera_gyro_frame               ← 驱动发布 @ 30 Hz
                          └── camera_gyro_optical_frame       ← 驱动发布 @ 30 Hz
```

## 坐标系详情

### 根坐标系

| 坐标系 | 父坐标系 | 发布者 | 频率 | 类型 |
|---|---|---|---|---|
| `map` | (根) | `visual_slam_node` | 30 Hz | 世界固定 |
| `odom` | `map` | `visual_slam_node` | 30 Hz | 连续漂移 |
| `base_link` | `odom` | `visual_slam_node` | 30 Hz | 机器人本体 |

### 静态变换

| 变换 | 数值 | 发布者 |
|---|---|---|
| `base_link → camera_link` | x=0.15, y=0, z=0.35, rpy=0 | `static_transform_publisher`（launch 文件） |

### 动态变换（相机驱动）

| 变换 | 频率 | 说明 |
|---|---|---|
| `camera_link → camera_left_ir_frame` | 30 Hz | 单位变换（传感器原点） |
| `camera_left_ir_frame → camera_left_ir_optical_frame` | 30 Hz | 光轴约定旋转 |
| `camera_left_ir_frame → camera_right_ir_frame` | 30 Hz | y=-0.09515m（基线） |
| `camera_right_ir_frame → camera_right_ir_optical_frame` | 30 Hz | 光轴约定旋转 |
| `camera_left_ir_frame → camera_accel_frame` | 30 Hz | IMU 加速度计偏移 |
| `camera_left_ir_frame → camera_gyro_frame` | 30 Hz | IMU 陀螺仪偏移 |

### 光轴坐标系约定

所有 `*_optical_frame` 变换采用标准 ROS 光轴约定：
- 原方向: x-前, y-左, z-上 → 新方向: x-右, y-下, z-前
- 旋转四元数: (x=-0.5, y=0.5, z=-0.5, w=0.5) — 绕前轴旋转 180°

## VSLAM 发布的变换

### odom → base_link

30 Hz 发布，来自双目 VIO 位姿估计。这是核心里程计输出。

- 连续、平滑
- 随时间漂移（`enable_localization_n_mapping: false` 时无回环校正）
- Nav2 局部规划使用此变换

### map → odom

30 Hz 发布。未开启定位时初始为单位变换。
开启定位后，检测到回环时更新 map→odom。

## 验证命令

```bash
# 完整 TF 树
ros2 run tf2_tools view_frames

# 检查特定变换
ros2 run tf2_ros tf2_echo base_link camera_link

# 监控 TF 频率
ros2 topic hz /tf

# 检查 TF 错误
ros2 run tf2_ros tf2_monitor

# 验证 REP-105 链
ros2 run tf2_ros tf2_echo map base_link
```

## 已知 TF 问题

1. **base_link 初始不可见**：静态 TF 发布者创建 `base_link → camera_link`，但 `base_link` 仅在 VSLAM 发布 `odom → base_link` 后才可见。属于正常现象 — VSLAM 必须先完成初始化。

2. **camera_link 双父节点疑问**：VSLAM 发布 `odom → base_link`，静态 TF 发布 `base_link → camera_link`。无冲突 — 两者正确串联。

3. **光轴坐标系约定**：Orbbec 驱动使用 ROS 标准光轴约定，与 Isaac ROS VSLAM 兼容。

## 未来 TF 扩展

```
map
 └── odom
      └── base_footprint        (来自 robot_state_publisher)
           └── base_link        (来自 VSLAM + 静态变换)
                ├── camera_link (当前)
                │    └── ... 传感器坐标系
                ├── imu_link    (静态)
                └── lidar_link  (未来)
```
