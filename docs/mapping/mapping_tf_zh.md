# 建图 TF 坐标树 — 中文

## 必需的 TF 树

```
map                           ← 发布者：Isaac ROS Visual SLAM
└── odom                      ← 发布者：Isaac ROS Visual SLAM
    └── base_link             ← 发布者：Isaac ROS Visual SLAM
        └── camera_link       ← 发布者：static_transform_publisher（宿主机）
            ├── camera_depth_optical_frame   ← 发布者：相机驱动
            ├── camera_color_optical_frame   ← 发布者：相机驱动
            ├── camera_left_ir_optical_frame ← 发布者：相机驱动
            └── camera_right_ir_optical_frame ← 发布者：相机驱动
```

## 各帧详细说明

### map
- **发布者**：Isaac ROS Visual SLAM
- **类型**：动态（每帧更新）
- **父帧**：无（世界原点）
- **用途**：全局参考帧，原点为 VSLAM 初始化时的位姿

### odom
- **发布者**：Isaac ROS Visual SLAM
- **类型**：动态（连续变化）
- **父帧**：map
- **用途**：REP-105 里程计帧，随时间漂移

### base_link
- **发布者**：Isaac ROS Visual SLAM
- **类型**：动态（每帧更新）
- **父帧**：odom
- **用途**：机器人基座帧，由视觉里程计估计

### camera_link
- **发布者**：static_transform_publisher（宿主机）
- **类型**：静态
- **父帧**：base_link
- **偏移量**：x=0.15, y=0.0, z=0.35
- **用途**：相机传感器安装帧

### camera_color_optical_frame
- **发布者**：相机驱动 (orbbec_camera)
- **类型**：静态（来自相机标定）
- **父帧**：camera_link（经由 camera_color_frame）
- **用途**：彩色/深度传感器的光学帧（z轴向前）
- **注意**：当 `depth_registration: true` 时，深度图对齐到此帧

### camera_left_ir_optical_frame
- **发布者**：相机驱动
- **类型**：静态
- **父帧**：camera_link
- **用途**：左红外传感器光学帧

### camera_right_ir_optical_frame
- **发布者**：相机驱动
- **类型**：静态
- **父帧**：camera_link
- **基线**：距左红外 95.15mm
- **用途**：右红外传感器光学帧

## TF 发布者汇总

| 发布者 | 位置 | 发布的变换 | 频率 |
|--------|------|-----------|------|
| Isaac ROS Visual SLAM | Docker | map→odom, odom→base_link | 30 Hz |
| static_transform_publisher | 宿主机 | base_link→camera_link | 静态 |
| 相机驱动 (orbbec_camera) | 宿主机 | camera 内部各帧 | 30 Hz |

## Nvblox 如何使用 TF

### 1. 位姿估计
- 查询 `robot_frame` (base_link) 在 `global_frame` (map) 中的位姿
- 通过以下链路解算相机位姿：深度图 frame_id → camera_link → base_link → map
- `use_tf_transforms: true` 启用此模式

### 2. 地图清理
- 使用 `map_clearing_frame_id` (camera_link) 确定要清理的地图区域
- 当 `map_clearing_radius_m < 0` 时禁用

## 验证命令

### 查看 TF 树
```bash
# 生成完整 TF 树 PDF
ros2 run tf2_tools view_frames

# 监控 TF 频率
ros2 topic hz /tf

# 检查特定变换
ros2 run tf2_ros tf2_echo map base_link
```

### 检查 frame 一致性
```bash
# 验证深度图 frame
ros2 topic echo /camera/depth/image_raw --once | grep frame_id
# 预期：frame_id: camera_color_optical_frame

# 验证 ESDF frame
ros2 topic echo /nvblox_node/static_esdf_pointcloud --once | grep frame_id
# 预期：frame_id: map
```

## 常见 TF 问题

### "Lookup transform failed for frame camera_link"
**原因**：Visual SLAM 未运行或尚未初始化。
**解决**：等待 VSLAM 发布 map→odom→base_link。使用 `ros2 topic hz /tf` 确认。

### 缺少 camera_link → camera_color_optical_frame
**原因**：相机驱动未发布 TF 帧。
**解决**：确保相机配置中 `publish_tf: true`。

### 多个 map 帧（TF 冲突）
**原因**：两个 SLAM 源同时发布 map→odom。
**解决**：只运行一个 VSLAM 实例。

### 帧时间戳不匹配
**原因**：相机时间域与 VSLAM 不一致。
**解决**：确保相机配置中 `time_domain: global`，使用系统单调时钟。

### 光学帧方向错误
**说明**：光学帧约定为 z 向前、x 向右、y 向下。
**注意**：Gemini 335L 的相机驱动已正确处理光学帧方向，无需手动调整。
