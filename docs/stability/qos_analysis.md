# QoS 兼容性分析

**日期**：2026-05-20

---

## 当前 QoS 配置

### 相机 Topic（orbbec_camera）

| Topic | QoS 配置 | 可靠性 | 持久性 | 队列深度 | 备注 |
|-------|---------|--------|--------|---------|------|
| `/camera/depth/image_raw` | SENSOR_DATA | RELIABLE | VOLATILE | 5 | 默认传感器 QoS |
| `/camera/left_ir/image_raw` | SENSOR_DATA | RELIABLE | VOLATILE | 5 | |
| `/camera/right_ir/image_raw` | SENSOR_DATA | RELIABLE | VOLATILE | 5 | |
| `/camera/depth/camera_info` | SENSOR_DATA | RELIABLE | VOLATILE | 5 | |
| `/camera/depth/points` | SENSOR_DATA | RELIABLE | VOLATILE | 5 | |

### VSLAM Topic（Isaac ROS）

| Topic | QoS | 备注 |
|-------|-----|------|
| `/visual_slam/tracking/odometry` | SENSOR_DATA | 30 Hz 里程计 |
| `/visual_slam/status` | SENSOR_DATA | 诊断状态 |
| `/tf` | SENSOR_DATA | 30 Hz 动态变换 |

### Nvblox Topic

| Topic | QoS 配置 | 备注 |
|-------|---------|------|
| `/nvblox_node/static_occupancy_grid` | `input_qos: SENSOR_DATA` | 以 5 Hz 发布 |
| `/nvblox_node/combined_occupancy_grid` | 同上 | |
| `/nvblox_node/mesh` | 同上 | |
| `/nvblox_node/static_map_slice` | 同上 | costmap_bridge 实际订阅 |

### Nav2 QoS 需求（来自 nav2_params.yaml）

| 节点 | Topic | 所需 QoS |
|------|-------|---------|
| global_costmap | `/map` | TRANSIENT_LOCAL, RELIABLE |
| local_costmap | `/camera/depth/points` | SENSOR_DATA (默认) |
| bt_navigator | `/visual_slam/tracking/odometry` | 默认 |
| bt_navigator | `/tf` | 默认 |

## 已识别的问题

### 问题 1：持久性不匹配 — Nvblox → Nav2（严重，已修复）✅

**Nvblox 发布**：VOLATILE 持久性
**Nav2 global_costmap 期望**：TRANSIENT_LOCAL 持久性（通过 `map_subscribe_transient_local: true`）

**问题**：Nvblox 以 VOLATILE 持久性发布占用栅格。Nav2 的 static_layer 配置为 `map_subscribe_transient_local: true`，需要 TRANSIENT_LOCAL。TRANSIENT_LOCAL 的订阅者可以接收 VOLATILE 消息，但也会向发布者请求历史数据，而 VOLATILE 发布者无法提供。这会导致 QoS 不匹配警告（非错误）。

**解决方案**：使用 costmap_bridge 转换 VOLATILE → TRANSIENT_LOCAL：
```python
pub_qos = QoSProfile(
    depth=1,
    durability=DurabilityPolicy.TRANSIENT_LOCAL,
    reliability=ReliabilityPolicy.RELIABLE,
)
```
✅ costmap_bridge 已部署并正常工作。

### 问题 2：Nvblox 占用栅格订阅者 = 0（已修复）✅

`/nvblox_node/static_occupancy_grid` 和 `/nvblox_node/combined_occupancy_grid` 历史上显示 0 订阅者。costmap_bridge 启动后，`/nvblox_node/static_occupancy_grid` 现在有 1 个订阅者，数据被中继到 `/map`。

### 问题 3：相机点云 QoS

相机的 `/camera/depth/points` 使用 SENSOR_DATA QoS（RELIABLE + VOLATILE）。Nav2 的 voxel_layer 与此兼容。但高带宽点云（约 5-10 MB/s）上的 RELIABLE QoS 可能导致：
- 重传阻塞
- 丢包时延迟增加

**建议**：点云考虑使用 BEST_EFFORT：
```python
# 在相机启动参数中
point_cloud_qos: "BEST_EFFORT"
```

### 问题 4：TF QoS

`/tf` Topic 承载所有动态变换（map→odom→base_link + 相机内部 TF）。以 30 Hz 频率携带 15+ 个变换，接近默认 TF buffer 容量。如果订阅者有慢回调，TF 消息会累积。

**实测**：当前 TF 速率为约 80 Hz（VSLAM 30 Hz + 相机 30 Hz 叠加）。

**建议**：增大 TF buffer：
```cpp
// 在订阅者中
tf_buffer_ = std::make_shared<tf2_ros::Buffer>(get_clock(), tf2::Duration(10.0));  // 10s buffer
```

### 问题 5：Nvblox 输入队列丢弃

Nvblox 配置：`maximum_input_queue_length: 10`

30 Hz 深度输入配合可能的 VSLAM 抖动，10 帧输入队列（约 333 ms 缓冲）可能在短暂处理峰值时溢出，导致丢帧。

**建议**：增大至 30 帧（约 1 秒缓冲）：
```yaml
maximum_input_queue_length: 30
```

## QoS 兼容性矩阵

### 发布者 → 订阅者

| 数据流 | 发布者 QoS | 所需订阅者 QoS | 兼容？ |
|--------|-----------|---------------|--------|
| 相机 → VSLAM（立体 IR） | SENSOR_DATA | SENSOR_DATA | ✅ 是 |
| 相机 → Nvblox（深度） | SENSOR_DATA | SENSOR_DATA (input_qos) | ✅ 是 |
| VSLAM → TF（tf） | SENSOR_DATA | 默认 | ✅ 是 |
| Nvblox → costmap_bridge（占用栅格） | SENSOR_DATA (VOLATILE) | VOLATILE + RELIABLE | ✅ 是 |
| costmap_bridge → Nav2（/map） | TRANSIENT_LOCAL | TRANSIENT_LOCAL | ✅ 是 |
| 相机 → Nav2（点云） | SENSOR_DATA | 默认 | ✅ 是 |
| VSLAM → Nav2（里程计） | SENSOR_DATA | 默认 | ✅ 是 |

### 已知不兼容

| 数据流 | 发布者 | 订阅者 | 不匹配类型 | 严重性 |
|--------|--------|--------|-----------|--------|
| Nvblox → Nav2（直接） | VOLATILE | TRANSIENT_LOCAL | 持久性降级 | ⚠️ 仅警告 |

## 建议措施

1. ✅ **使用 costmap_bridge** 作为单一 QoS 转换点（VOLATILE → TRANSIENT_LOCAL）
2. **将相机点云设为 BEST_EFFORT** 以提升性能
3. **将 Nvblox 输入队列从 10 增大到 30**
4. **将所有订阅者的 TF buffer 从默认（5s）增大到 10s**
5. **在系统监控中添加 QoS 验证**（周期性检查 QoS 不匹配）
