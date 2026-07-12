---
status: current
last_verified: 2026-07-09
verified_against: launch/perception/perception_bringup.launch.py + src/perception/nvblox/launch/nvblox_bringup.launch.py
---

# Mapping Pipeline — Gemini 335L → VSLAM → Nvblox

> GPU 加速 3D 建图管线：从深度相机到 TSDF/ESDF 占据地图

---

## 1. Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        HOST (Jetson Orin NX)                        │
│                                                                     │
│  ┌──────────────────┐                                               │
│  │ Gemini 335L      │                                               │
│  │ ├─ Left IR ──────────┐                                          │
│  │ ├─ Right IR ─────────┤                                          │
│  │ ├─ Depth ────────────┼────┐                                     │
│  │ └─ TF (camera)       │    │                                     │
│  └──────────────────────┘    │                                     │
└──────────────────────────────┼─────────────────────────────────────┘
                               │
                   DDS/ROS2    │         DDS/ROS2
                  (domain 99)  │    (domain 99)
                               ▼    ▼
┌─────────────────────────────────────────────────────────────────────┐
│                  DOCKER (ros2_framework:dev)                         │
│                                                                     │
│  ┌─────────────────────────┐    ┌──────────────────────────────┐   │
│  │ Isaac ROS Visual SLAM   │    │ Nvblox                        │   │
│  │ (cuVSLAM 12.6)          │    │ (GPU TSDF/ESDF)               │   │
│  │                         │    │                               │   │
│  │ Input:                  │    │ Input:                        │   │
│  │  - Stereo IR images     │    │  - Depth image                │   │
│  │  - Camera info          │    │  - Camera info               │   │
│  │                         │    │  - TF (map→base_link)         │   │
│  │ Output:                 │    │                               │   │
│  │  - /tf                  │    │ Output:                       │   │
│  │    map→odom→base_link   │───→│  - /nvblox_node/map_slice    │   │
│  │  - /visual_slam/        │    │  - /nvblox_node/mesh          │   │
│  │    tracking/odometry    │    │  - /nvblox_node/              │   │
│  └─────────────────────────┘    │    combined_esdf_slice        │   │
│                                  └──────────────────────────────┘   │
│                                                                     │
│  Launched together via: ros2 launch perception perception_bringup   │
└─────────────────────────────────────────────────────────────────────┘
```

## 2. Pipeline Stages

### Stage 1: Camera Acquisition (HOST)
- Gemini 335L streams stereo IR (left/right) and depth
- Camera driver publishes TF frames and camera_info
- Static TF: `base_link` → `camera_link` (x=0.15, z=0.35)

### Stage 2: Visual Odometry (Docker, GPU)
- cuVSLAM 12.6 processes stereo IR pair
- Estimates 6-DOF pose via visual-inertial odometry
- Publishes TF: `map` → `odom` → `base_link`
- Publishes odometry at ~30 Hz

### Stage 3: TSDF Integration (Docker, GPU)
- Nvblox receives depth image + camera_info
- Resolves `camera_link` pose in `map` frame via TF lookup
- Back-projects depth rays into 3D point cloud
- Integrates points into TSDF voxel grid (5cm resolution)
- Updates ESDF distances from TSDF

### Stage 4: Output Publication (Docker)
- `/nvblox_node/map_slice` — OccupancyGrid for Nav2
- `/nvblox_node/combined_esdf_slice` — ESDF 2D slice
- `/nvblox_node/mesh` — 3D mesh for RViz visualization

## 3. Launch Methods

### Method 1: Full Perception Pipeline (Recommended)

```bash
# Inside Docker container
ros2 launch perception perception_bringup.launch.py
```

This launches VSLAM (t=0s) and Nvblox (t=3s) with proper timing.

### Method 2: Complete System

```bash
# Inside Docker container — everything including camera, perception, navigation
ros2 launch system system_bringup.launch.py
```

### Method 3: Nvblox Standalone (VSLAM Required)

```bash
# Requires VSLAM already running (for TF)
ros2 launch nvblox_mapping nvblox_bringup.launch.py
```

### Method 4: Disable ESDF

```bash
# If ESDF is not needed (saves GPU memory)
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

## 4. Parameter Tuning

### Voxel Size Trade-offs

| voxel_size | Memory (100m³) | Detail | GPU Load |
|------------|----------------|--------|----------|
| 0.02m | ~1.2 GB | High | High |
| 0.05m | ~80 MB | Medium | Medium |
| 0.10m | ~10 MB | Low | Low |

Default: **0.05m** (good balance on Orin NX 16GB)

### ESDF Slice Height

```yaml
# nvblox_base.yaml
static_mapper:
  esdf_slice_height: 0.0       # Ground level
  esdf_slice_min_height: -0.1  # Below floor (catches dips)
  esdf_slice_max_height: 0.3   # Above floor (catches low obstacles)
```

### Integration Rate

- `integrate_depth_rate_hz: 30` — Full camera rate, best map quality
- `update_esdf_rate_hz: 10` — 10Hz update for real-time planning
- `update_mesh_rate_hz: 5` — Lower to save GPU

### Map Clearing

- `map_clearing_radius_m: -1.0` — Disabled (VSLAM handles drift)
- Set to ~7.0 to clear map outside a radius around the robot

## 5. Performance Notes (Orin NX)

- GPU memory: ~2-3 GB for Nvblox layers at 5cm voxels
- CPU: VSLAM uses 1-2 cores, Nvblox uses 1 core
- Depth bandwidth: ~12 MB/s (640×400×2 bytes × 30Hz)
- TF bandwidth: negligible
- Total DDS bandwidth: ~15-20 MB/s
- `ROS_DOMAIN_ID`: **99** (set in docker-compose)

## 6. Verification Checklist

- [ ] Camera publishing: `ros2 topic hz /camera/left_ir/image_raw` → ~30 Hz
- [ ] Depth publishing: `ros2 topic hz /camera/depth/image_raw` → ~30 Hz
- [ ] VSLAM TF chain: `ros2 run tf2_ros tf2_echo map base_link` → updating
- [ ] Nvblox map: `ros2 topic hz /nvblox_node/map_slice` → ~5 Hz
- [ ] Nvblox mesh: `ros2 topic hz /nvblox_node/mesh` → ~5 Hz
- [ ] RViz shows TSDF voxels and ESDF slice
- [ ] No CUDA or TF lookup errors in Nvblox logs
- [ ] `ros2 topic info /nvblox_node/map_slice` shows frame_id: map

## 7. Next Step: Navigation

After the mapping pipeline is running:
→ [Navigation Pipeline Guide](../navigation/navigation_pipeline.md)
→ [Official Startup Guide](../navigation/startup_guide.md)
