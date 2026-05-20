# Mapping Pipeline — Gemini 335L → VSLAM → Nvblox

## Data Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                        HOST (Jetson Orin NX)                        │
│                                                                     │
│  ┌──────────────────┐                                               │
│  │ Gemini 335L      │                                               │
│  │                  │                                               │
│  │ ├─ Left IR ──────────┐                                          │
│  │ ├─ Right IR ─────────┤                                          │
│  │ ├─ Depth ────────────┼────┐                                     │
│  │ ├─ Color             │    │                                     │
│  │ ├─ IMU               │    │                                     │
│  │ └─ TF (camera)       │    │                                     │
│  └──────────────────┘   │    │                                     │
└─────────────────────────┼────┼─────────────────────────────────────┘
                          │    │
              DDS/ROS2    │    │         DDS/ROS2
         (domain 30)      │    │    (domain 30)
                          ▼    ▼
┌─────────────────────────────────────────────────────────────────────┐
│                  DOCKER (isaac_ros_dev-aarch64)                      │
│                                                                     │
│  ┌─────────────────────────┐    ┌──────────────────────────────┐   │
│  │ Isaac ROS Visual SLAM   │    │ Nvblox                        │   │
│  │ (cuVSLAM 12.6)          │    │ (GPU TSDF/ESDF)               │   │
│  │                         │    │                               │   │
│  │ Input:                  │    │ Input:                        │   │
│  │  - Stereo IR images     │    │  - Depth image (848x480 Y16) │   │
│  │  - Camera info          │    │  - Camera info               │   │
│  │                         │    │  - TF (map→base_link)         │   │
│  │ Output:                 │    │                               │   │
│  │  - /tf                  │    │ Output:                       │   │
│  │    map→odom→base_link   │───→│  - TSDF Voxel Layer          │   │
│  │  - /visual_slam/        │    │  - ESDF Slice (2D)           │   │
│  │    tracking/odometry    │    │  - Occupancy Grid            │   │
│  │  - /visual_slam/        │    │  - Mesh                      │   │
│  │    tracking/vo_path     │    │  - ESDF PointCloud           │   │
│  └─────────────────────────┘    └──────────────────────────────┘   │
│                                                                     │
│  Both run in shared component_container_mt (multi-threaded)        │
└─────────────────────────────────────────────────────────────────────┘
```

## Pipeline Stages

### Stage 1: Camera Acquisition (Host)
- Gemini 335L streams stereo IR (848x480, Y8, 30Hz) and depth (848x480, Y16, 30Hz)
- Depth is hardware-registered to color frame (`camera_color_optical_frame`)
- Camera driver publishes TF frames and camera_info
- Static TF: `base_link` → `camera_link` (mount offset: x=0.15, z=0.35)

### Stage 2: Visual Odometry (Docker, GPU)
- cuVSLAM 12.6 processes stereo IR pair
- Estimates 6-DOF pose via visual-inertial odometry
- Publishes TF: `map` → `odom` → `base_link`
- Publishes odometry at frame rate

### Stage 3: TSDF Integration (Docker, GPU)
- Nvblox receives depth image + camera_info
- Resolves `camera_link` pose in `map` frame via TF lookup
- Back-projects depth rays into 3D point cloud
- Integrates points into TSDF voxel grid (5cm resolution)
- Updates ESDF distances from TSDF

### Stage 4: Output Publication (Docker)
- `/nvblox_node/tsdf_layer` — VoxelBlockLayer for RViz
- `/nvblox_node/static_esdf_pointcloud` — 2D ESDF slice for navigation
- `/nvblox_node/static_map_slice` — DistanceMapSlice (Nav2-compatible)
- `/nvblox_node/static_occupancy_grid` — OccupancyGrid
- `/nvblox_node/mesh` — 3D mesh for visualization

## Launch Methods

### Method 1: Full Pipeline (Recommended)
```bash
# Host: Launch camera
ros2 launch camera_driver camera.launch.py enable_point_cloud:=false

# Docker: Launch VSLAM + Nvblox
./scripts/run_mapping_docker.sh
```

### Method 2: Standalone Nvblox (VSLAM pre-running)
```bash
./scripts/run_nvblox_docker.sh
```

### Method 3: Direct Python Launcher (Inside Docker)
```bash
docker run --rm -it --runtime=nvidia --gpus all \
    --network host --privileged \
    -e ROS_DOMAIN_ID=30 \
    -v $(pwd):/workspaces/ros2_framework:rw \
    isaac_ros_dev-aarch64:latest bash

# Inside container:
source /opt/ros/humble/setup.bash
python3 /workspaces/ros2_framework/scripts/launch_nvblox.py --with-vslam --debug
```

## Parameter Tuning

### Voxel Size Trade-offs
| voxel_size | Memory (100m³) | Detail | GPU Load |
|------------|----------------|--------|----------|
| 0.02m | ~1.2 GB | High | High |
| 0.05m | ~80 MB | Medium | Medium |
| 0.10m | ~10 MB | Low | Low |

Default: **0.05m** (good balance on Orin NX 16GB)

### ESDF Slice Height
The ESDF 2D slice parameters control which horizontal plane is used for navigation:

```yaml
static_mapper:
  esdf_slice_height: 0.0       # Ground level
  esdf_slice_min_height: -0.1  # Below floor (catches dips)
  esdf_slice_max_height: 0.3   # Above floor (catches low obstacles)
```

Adjust based on robot mounting height and obstacle clearance needs.

### Integration Rate
- `integrate_depth_rate_hz: 30` — Full camera rate, best map quality
- `update_esdf_rate_hz: 10` — 10Hz update for real-time planning
- `update_mesh_rate_hz: 5` — Lower to save GPU

### Map Clearing
- `map_clearing_radius_m: -1.0` — Disabled (VSLAM handles drift)
- Set to ~7.0 to clear map outside a radius around the robot

## Performance Notes (Orin NX)

- GPU memory: ~2-3 GB for Nvblox layers at 5cm voxels
- CPU: VSLAM uses 1-2 cores, Nvblox uses 1 core
- Depth bandwidth: ~12 MB/s (848x480x2 bytes x 30Hz)
- TF bandwidth: negligible
- Total DDS bandwidth: ~15-20 MB/s

## Verification Checklist

After launching the pipeline, verify:

- [ ] `ros2 topic list | grep nvblox` shows all expected topics
- [ ] `ros2 topic echo /nvblox_node/static_esdf_pointcloud --once` shows data with `frame_id: map`
- [ ] `ros2 topic info /camera/depth/image_raw` shows Subscription count: 1
- [ ] `ros2 topic info /tf` shows Publisher count: 2 (VSLAM + camera)
- [ ] `ros2 run tf2_tools view_frames` shows `map → odom → base_link → camera_link`
- [ ] RViz shows TSDF voxels and ESDF pointcloud
- [ ] No CUDA or TF lookup errors in Nvblox logs
