# TF 树分析

**日期**：2026-05-20
**最后有效 TF 快照**：2026-05-18 21:34:08 (巡检前) → 2026-05-20 22:00 (修复后)

---

## 预期 TF 树

```
map → odom → base_link → camera_link → camera_depth_frame → camera_left_ir_frame → camera_left_ir_optical_frame
                                     → camera_depth_frame → camera_right_ir_frame → camera_right_ir_optical_frame
```

## 当前状态：活跃（修复后）

相机重启后，TF 树已完全恢复动态发布。

### 关键指标

| 指标 | 巡检前 | 修复后 |
|------|--------|--------|
| TF 发布者 | 0 | 2 (VSLAM + 相机) |
| TF 订阅者 | 0 | 6 |
| TF 速率 | 0 Hz | ~80 Hz |
| map 帧 | 不存在 | ✅ 活跃 |
| odom 帧 | 不存在 | ✅ 活跃 |
| base_link 帧 | 静态 | ✅ 活跃 |

### 静态变换 (camera.launch.py)

| 父帧 | 子帧 | X | Y | Z | 发布者 |
|------|------|---|---|---|---------|
| base_link | camera_link | 0.15 | 0.0 | 0.35 | static_transform_publisher |

### 动态变换 (Visual SLAM)

| 父帧 | 子帧 | 速率 | 发布者 |
|------|------|------|--------|
| map | odom | 30 Hz | VisualSlamNode |
| odom | base_link | 30 Hz | VisualSlamNode |

### 相机内部变换 (orbbec_camera)

| 父帧 | 子帧 | 速率 |
|------|------|------|
| camera_link | camera_depth_frame | 30 Hz |
| camera_depth_frame | camera_color_frame | 30 Hz |
| camera_depth_frame | camera_left_ir_frame | 30 Hz |
| camera_depth_frame | camera_right_ir_frame | 30 Hz |
| camera_depth_frame | camera_accel_frame | 30 Hz |
| camera_depth_frame | camera_gyro_frame | 30 Hz |
| camera_left_ir_frame | camera_left_ir_optical_frame | 30 Hz |
| camera_right_ir_frame | camera_right_ir_optical_frame | 30 Hz |
| camera_color_frame | camera_color_optical_frame | 30 Hz |
| camera_depth_frame | camera_depth_optical_frame | 30 Hz |
| camera_accel_frame | camera_accel_optical_frame | 30 Hz |
| camera_gyro_frame | camera_gyro_optical_frame | 30 Hz |

## 已识别的问题

### 问题 1：static_transform_publisher 时间戳 = 0.0（中等）

`base_link → camera_link` 静态 TF 发布时时间戳为 `0.0`，这意味着相对任何真实时间戳它始终“在过去”。这可能导致：
- `tf2_ros::Buffer::lookupTransform()` 指定时间查找时失败
- tf2 时间回溯检查异常

**修复方案**：将 `static_transform_publisher` 替换为 `tf2_ros::StaticTransformBroadcaster`：
```python
# 在 camera.launch.py 中
# 当前方案可接受，但长期应替换为 StaticTransformBroadcaster
```

当前基于节点的方案是可接受的，但为了正确处理时间戳，应替换为正式的 StaticTransformBroadcaster。

### 问题 2：VSLAM Base Frame 与相机光学帧不匹配（严重）

**配置**：
- `visual_slam_params.yaml`：`base_frame: "camera_link"`
- `launch_nvblox.py`：覆盖为 `base_frame: "base_link"`
- `camera_optical_frames`：`["camera_left_ir_optical_frame", "camera_right_ir_optical_frame"]`

VSLAM 节点需要从 `base_frame` 到每个 `camera_optical_frame` 的 TF 链。使用 `base_frame: "base_link"` 时，链长为 4 跳：
```
base_link → camera_link → camera_depth_frame → camera_left_ir_frame → camera_left_ir_optical_frame
```

**修复方案**：将 `base_frame` 统一设为 `"camera_link"` 以缩短 TF 链：
```yaml
base_frame: "camera_link"
camera_optical_frames:
  - "camera_left_ir_optical_frame"
  - "camera_right_ir_optical_frame"
```

### 问题 3：VSLAM TF 漂移累积

未启用回环检测（`enable_localization_n_mapping: false`），`map → odom` 变换随时间无限制漂移。Nvblox 使用此 TF 进行 TSDF 集成，漂移导致地图畸变。

**缓解措施**：当地图质量下降时启用回环检测，或周期性重置地图帧。

### 问题 4：Nvblox 帧 ID 一致性

- `nvblox_base.yaml`：`global_frame: "map"`, `robot_frame: "base_link"`, `map_clearing_frame_id: "camera_link"`
- `launch_nvblox.py` 覆盖：`global_frame: "map"`, `robot_frame: "base_link"`, `map_clearing_frame_id: "camera_link"`

配置一致。但 `map_clearing_frame_id: "camera_link"` 需要 `base_link → camera_link` TF（即存在时间戳=0.0 问题的静态 TF）。

### 问题 5：Nav2 Global Costmap TF 查找失败 🔶

Nav2 global_costmap 激活时报错：
```
Timed out waiting for transform from base_link to map
Invalid frame ID "map" passed to canTransform argument target_frame - frame does not exist
```

此问题与 DDS 发现无关 — `/tf` Topic 正常发布且 `frame_id: map` 存在于消息中。可能是 TF2 buffer 内部的帧注册时序问题，需要进一步调试。

## TF 健康检查

### 检查命令
```bash
# 查看当前 TF 树
ros2 run tf2_tools view_frames

# 监控 TF 速率
ros2 run tf2_ros tf2_monitor --transforms map odom base_link camera_link

# 检查特定变换
ros2 run tf2_ros tf2_echo odom base_link
```

### 预期值
| 变换 | 速率 | 最大延迟 | 1 分钟最大漂移 |
|------|------|----------|----------------|
| map → odom | 30 Hz | < 100 ms | < 0.05m |
| odom → base_link | 30 Hz | < 100 ms | N/A (里程计) |
| base_link → camera_link | 静态 | N/A | N/A |

## 建议措施

1. 修复 static_transform_publisher 时间戳（使用 StaticTransformBroadcaster）
2. 将 VSLAM `base_frame` 对齐为 `camera_link` 以缩短 TF 链
3. 添加 TF 超时监控（`tf2_ros::Buffer`，100ms 超时）
4. 在系统监控中启用周期性 TF 验证
5. 每 60 秒记录 TF 树快照用于漂移分析
6. 调试 global_costmap TF buffer 无法注册 `map` 帧的问题
