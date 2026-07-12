---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/mapping_topics.md
translated_date: 2026-07-09
---

# 建图 Topic 参考（中文版）

> Nvblox 3D 建图相关的所有 Topic 列表

---

## 输入 Topic（Nvblox 订阅）

| Topic | 类型 | 速率 | 来源 |
|-------|------|------|------|
| `/camera/depth/image_raw` | `sensor_msgs/Image` | 30 Hz | orbbec_camera（宿主机） |
| `/camera/depth/camera_info` | `sensor_msgs/CameraInfo` | latch | orbbec_camera（宿主机） |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | Visual SLAM |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | static_transform_publisher |

## 输出 Topic（Nvblox 发布）

| Topic | 类型 | 速率 | 消费者 |
|-------|------|------|--------|
| `/nvblox_node/map_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | costmap_bridge → Nav2 |
| `/nvblox_node/combined_esdf_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2、RViz |
| `/nvblox_node/mesh` | `visualization_msgs/Marker` | ~5 Hz | RViz |

> **注意**：旧文档引用了 `/nvblox_node/static_map_slice` 和 `/nvblox_node/static_esdf_pointcloud`，这些是旧版 Nvblox 的 Topic 名称。

## Bridge 输出（costmap_bridge）

| Topic | 类型 | 速率 | QoS |
|-------|------|------|-----|
| `/map` | `nav_msgs/OccupancyGrid` | ~5 Hz | TRANSIENT_LOCAL |

## 验证命令

```bash
ros2 topic list | grep nvblox
ros2 topic hz /nvblox_node/map_slice
ros2 topic echo /nvblox_node/map_slice --once | grep frame_id
ros2 topic hz /map
ros2 topic info /map --verbose | grep -i durability
```
