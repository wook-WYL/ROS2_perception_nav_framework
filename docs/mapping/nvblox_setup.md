---
status: current
last_verified: 2026-07-09
---

# Nvblox Setup Guide

> Nvblox GPU 加速 3D 建图 — 搭建与配置

---

## 1. Overview

Nvblox 从深度相机和 VSLAM 位姿重建 3D 场景，输出：

- **TSDF (Truncated Signed Distance Field)**: 3D 表面重建
- **ESDF (Euclidean Signed Distance Field)**: 到最近表面的距离
- **Occupancy Grid**: Nav2 兼容的占据栅格地图

## 2. Prerequisites

```bash
# Ensure these are running first:
# 1. Camera driver (HOST)
ros2 topic hz /camera/depth/image_raw      # → ~30 Hz

# 2. Visual SLAM (Docker)
ros2 run tf2_ros tf2_echo map base_link     # → updating
```

## 3. Launch

```bash
# Standalone Nvblox (VSLAM must be running)
ros2 launch nvblox_mapping nvblox_bringup.launch.py

# As part of perception stack
ros2 launch perception perception_bringup.launch.py

# As part of full system
ros2 launch system system_bringup.launch.py

# Without ESDF (saves GPU memory)
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

## 4. Configuration Files

| File | Purpose |
|------|---------|
| `src/perception/nvblox/config/nvblox_base.yaml` | Base parameters (frames, rates, TSDF) |
| `src/perception/nvblox/config/nvblox_gemini335l.yaml` | Gemini 335L-specific overrides |
| `config/nvblox/tsdf.yaml` | TSDF standalone params |
| `config/nvblox/esdf.yaml` | ESDF standalone params |

## 5. Key Parameters

### TSDF Voxel Size

```yaml
# nvblox_base.yaml
voxel_size: 0.05  # 5cm — balance detail vs memory
```

### Integration Rate

```yaml
integrate_depth_rate_hz: 30   # Full camera rate
update_esdf_rate_hz: 10       # Real-time Nav2 update
update_mesh_rate_hz: 5        # 3D visualization
```

### ESDF 2D Slice

```yaml
esdf_mode: "2d"
esdf_slice_height: 0.0        # Ground level
esdf_slice_min_height: -0.1
esdf_slice_max_height: 0.3
```

## 6. Verification

```bash
# Check Nvblox output
ros2 topic hz /nvblox_node/map_slice              # → ~5 Hz
ros2 topic hz /nvblox_node/mesh                   # → ~5 Hz
ros2 topic hz /nvblox_node/combined_esdf_slice    # → ~5 Hz

# Check map slice content
ros2 topic echo /nvblox_node/map_slice --once | grep frame_id
# Expected: frame_id: map

# Verify no CUDA errors
docker compose logs nvblox 2>&1 | grep -i error
```

## 7. GPU Memory

| Setting | Memory |
|---------|--------|
| 5cm voxels, 100m³ | ~80 MB |
| 2cm voxels, 100m³ | ~1.2 GB |

Reduce `voxel_size` if GPU memory is exhausted. Monitor with `nvidia-smi`.
