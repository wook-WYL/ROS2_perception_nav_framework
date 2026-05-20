# 导航 TF 坐标系树

> Nav2 导航所需的 TF 坐标系树 — 验证与调试

---

## 1. 要求的 TF 树 (REP-105)

```
map (世界固定, 慢速修正)
 └── odom (平滑漂移, 快速更新)
      └── base_link (机器人中心)
           ├── camera_link (深度传感器)
           │    └── camera_depth_optical_frame
           │    └── camera_left_ir_optical_frame
           │    └── camera_right_ir_optical_frame
           └── base_footprint (地面投影)
```

## 2. Nav2 TF 需求

| 坐标变换 | 发布者 | 频率 | Nav2 用途 |
|---|---|---|---|
| `map → odom` | Visual SLAM | ~1 Hz | 全局→局部坐标系修正 |
| `odom → base_link` | Visual SLAM | ~30 Hz | 里程计坐标系中的位姿 |
| `base_link → camera_link` | static_transform_publisher | static | 传感器安装位置 |
| `camera_link → camera_depth_optical_frame` | 相机驱动 | 30 Hz | 深度数据坐标系 |

## 3. 验证命令

### 3.1 检查完整链路

```bash
# 验证 map → base_link 是否可用
ros2 run tf2_ros tf2_echo map base_link

# 期望输出:
# At time <t>
# - Translation: [x, y, z]
# - Rotation: in Quaternion [...]
```

### 3.2 检查频率

```bash
# TF 频率应 >= 20 Hz
ros2 topic hz /tf

# 静态变换
ros2 topic info /tf_static
```

### 3.3 检查延迟

```bash
# 可视化 TF 树结构
ros2 run tf2_tools view_frames
# 打开 frames.pdf

# 监控 TF 时序
ros2 run tf2_ros tf2_monitor
```

### 3.4 检查 Frame 冲突

```bash
# 列出 TF buffer 中的所有 frame
ros2 run tf2_ros tf2_echo map base_link --timeout 1

# 检查重复的 frame 发布者
ros2 topic info /tf --verbose
```

## 4. 自动验证

```bash
# 运行完整 TF 验证
./scripts/verify_nav_tf.sh
```

## 5. 常见 TF 问题及修复

### 5.1 缺少 map → odom

**症状**：`Lookup would require extrapolation into the past`

**原因**：Visual SLAM 未发布 map→odom 变换（尚未触发回环检测）

**修复**：移动机器人产生回环，或用已知位姿初始化 VSLAM

### 5.2 TF 时间戳过期

**症状**：`Lookup would require extrapolation into the future`

**原因**：不同来源的 TF 时间戳未同步

**修复**：
```bash
# 检查时钟同步
ros2 topic echo /tf --once | grep stamp
# 所有时间戳应在 ~50ms 以内
```

### 5.3 Frame ID 不匹配

**症状**：Nav2 找不到 `base_link` 变换

**原因**：代价地图的 `robot_base_frame` 与 TF 树不匹配

**修复**：在 `nav2_params.yaml` 中验证：
```yaml
global_costmap:
  robot_base_frame: "base_link"   # 必须匹配 /tf
  global_frame: "map"             # 必须匹配 /tf

local_costmap:
  robot_base_frame: "base_link"   # 必须匹配 /tf
  global_frame: "odom"            # 必须匹配 /tf
```

### 5.4 里程计漂移

**症状**：机器人在图上逐渐漂移

**原因**：VIO 漂移累积（无回环检测）

**修复**：
- 在 Visual SLAM 中启用回环检测
- 添加轮式里程计融合
- 减小 `map_update_interval` 以提高修正频率

### 5.5 地图跳变

**症状**：回环检测修正时全局代价地图跳变

**原因**：正常的 REP-105 行为 — `map→odom` 变换允许跳变

**修复**：
- 这是预期行为
- Nav2 通过 `transform_tolerance` 处理
- 如果跳变导致规划失败，增大 `transform_tolerance`

## 6. Nav2 TF 时序预算

```
TF 时序预算:
  VSLAM odom→base_link:      33ms  (30 Hz)
  VSLAM map→odom 修正:      1000ms (1 Hz, 回环时)
  相机传感器数据:             33ms  (30 Hz)
  代价地图更新:              200ms  (5 Hz)
  规划器计算:               1000ms  (1 Hz)
  控制器计算:                 50ms  (20 Hz)

  端到端总延迟:              ~150ms (传感器 → cmd_vel)
```

## 7. TF 调试工具

```bash
# 树可视化
ros2 run tf2_tools view_frames
evince frames.pdf &

# 监控 TF 频率统计
ros2 topic hz /tf

# 检查特定变换的时效
ros2 run tf2_ros tf2_monitor --transforms map base_link

# 带时序的回显
ros2 run tf2_ros tf2_echo map base_link --ros-args -r __ns:=/robot_0
```
