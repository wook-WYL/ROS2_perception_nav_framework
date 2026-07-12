---
status: current
last_verified: 2026-07-09
verified_against: src/perception/nvblox/launch/nvblox_bringup.launch.py
---

# Mapping Topic Reference

> Nvblox 3D 建图相关的所有 Topic 列表

---

## Input Topics (Subscribed by Nvblox)

| Topic | Type | Rate | Source |
|-------|------|------|--------|
| `/camera/depth/image_raw` | `sensor_msgs/Image` | 30 Hz | orbbec_camera (HOST) |
| `/camera/depth/camera_info` | `sensor_msgs/CameraInfo` | latch | orbbec_camera (HOST) |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | Visual SLAM |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | static_transform_publisher |

## Output Topics (Published by Nvblox)

| Topic | Type | Rate | Consumer |
|-------|------|------|----------|
| `/nvblox_node/map_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | costmap_bridge → Nav2 global costmap |
| `/nvblox_node/combined_esdf_slice` | `nav_msgs/OccupancyGrid` | ~5 Hz | Nav2, RViz |
| `/nvblox_node/mesh` | `visualization_msgs/Marker` | ~5 Hz | RViz (3D visualization) |

> **Note**: Older docs referenced `/nvblox_node/static_map_slice` and `/nvblox_node/static_esdf_pointcloud`. These are from a previous Nvblox version.

## Bridge Output (costmap_bridge)

| Topic | Type | Rate | QoS |
|-------|------|------|-----|
| `/map` | `nav_msgs/OccupancyGrid` | ~5 Hz | TRANSIENT_LOCAL |

## Verification Commands

```bash
# Check all Nvblox topics
ros2 topic list | grep nvblox

# Verify output
ros2 topic hz /nvblox_node/map_slice
ros2 topic echo /nvblox_node/map_slice --once | grep frame_id

# Verify bridge
ros2 topic hz /map
ros2 topic info /map --verbose | grep -i durability
```
