---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/mapping_debug.md
translated_date: 2026-07-09
---

# 建图调试指南（中文版）

> Nvblox + VSLAM 建图管线调试

---

## 快速诊断

```bash
ros2 topic hz /camera/depth/image_raw          # → ~30 Hz
ros2 run tf2_ros tf2_echo map base_link         # → 更新中
ros2 node info /nvblox_node
ros2 topic hz /nvblox_node/map_slice            # → ~5 Hz
```

## 常见问题

### 无地图发布

```bash
ros2 topic hz /camera/depth/image_raw
ros2 run tf2_ros tf2_echo map base_link
ros2 topic echo /camera/depth/camera_info --once | grep -E "fx|width"
```

### ESDF Slice 为空

```bash
ros2 param get /nvblox_node esdf_mode  # 应为 "2d" 或 "3d"
ros2 topic echo /nvblox_node/combined_esdf_slice --once
```

### GPU 内存过高

```bash
nvidia-smi
# 如果 >80%，增大 nvblox_base.yaml 中的 voxel_size
```

### 地图随时间漂移

```bash
ros2 topic echo /visual_slam/tracking/odometry --once
ros2 topic hz /tf  # 应为 ~30 Hz
```
